import { AccessLost } from "./google.ts";
import type { Deps } from "./index.ts";
import { runDue } from "./reading.ts";
import {
  accountId,
  calendarId,
  challenge,
  decrypt,
  encrypt,
  hash,
  randomToken,
  Unreadable,
} from "./secrets.ts";

/** Where the app waits: the link on Android, and the first free port on a PC. */
const returnAddresses = [
  "dev.elpatron.app://calendar",
  "http://localhost:47821/calendar",
  "http://localhost:47822/calendar",
  "http://localhost:47823/calendar",
];
/** The errors of Google's page that the app is told as they are. */
const pageErrors = ["access_denied", "temporarily_unavailable"];
const calendarScopes = [
  "https://www.googleapis.com/auth/calendar.events.readonly",
  "https://www.googleapis.com/auth/calendar.calendarlist.readonly",
];

export function refuse(status: number, error: string): Response {
  return Response.json({ error }, { status });
}

/** Only its name: the message could have something of the person. */
export function logError(what: string, error: unknown): void {
  console.error(`${what}: ${error instanceof Error ? error.name : "unknown"}`);
}

/** Gives the page of Google, and a state that serves that person once. */
export async function connect(
  deps: Deps,
  person: string,
  { returnTo }: { returnTo: string },
): Promise<Response> {
  if (!returnAddresses.includes(returnTo)) return refuse(400, "bad_request");
  const state = randomToken();
  const verifier = randomToken();
  await deps.store.calendarBegin(person, await hash(state), verifier, returnTo);
  const url = deps.google.pageUrl({
    state,
    challenge: await challenge(verifier),
    redirectUri: redirectUri(deps),
  });
  return Response.json({ url, state });
}

/** Google comes back here, without a session: the app has to give the code with its own. */
export async function returned(deps: Deps, asked: URL): Promise<Response> {
  const state = asked.searchParams.get("state");
  const code = asked.searchParams.get("code");
  const error = asked.searchParams.get("error");
  if (!state || !(code || error)) return refuse(400, "bad_request");
  const returnTo = await deps.store.calendarReturnTo(await hash(state));
  if (!returnTo) return refuse(400, "bad_request");

  const location = new URL(returnTo);
  location.searchParams.set("state", state);
  if (error) {
    location.searchParams.set(
      "error",
      pageErrors.includes(error) ? error : "server_error",
    );
  } else {
    location.searchParams.set("code", code!);
  }
  return new Response(null, {
    status: 302,
    headers: { location: location.href, "cache-control": "no-store" },
  });
}

/** Changes the code for the access, and keeps it for the person who started. */
export async function finish(
  deps: Deps,
  person: string,
  { state, code }: { state: string; code: string },
): Promise<Response> {
  const { store, google, key } = deps;
  const verifier = await store.calendarTakeLogin(person, await hash(state));
  if (!verifier) return refuse(410, "expired");
  let given;
  try {
    given = await google.exchange(code, verifier, redirectUri(deps));
  } catch (error) {
    if (error instanceof AccessLost) return refuse(410, "expired");
    throw error;
  }

  const { sub, email, refreshToken, scopes } = given;
  if (!calendarScopes.every((scope) => scopes.includes(scope))) {
    await giveBack(deps, sub, refreshToken);
    return refuse(409, "no_access");
  }
  const account = await accountId(sub);
  let access;
  try {
    access = await encrypt(refreshToken, key);
    await store.calendarConnected(person, account, sub, email, access);
  } catch (error) {
    await giveBack(deps, sub, refreshToken);
    throw error;
  }
  try {
    await readList(deps, person, account, access);
  } catch (error) {
    // It is connected, and the task tries the list again.
    logError("the list of a new account", error);
  }
  // Calendars that were chosen before are due, and nothing else says so until the task.
  deps.background(runDue(deps, { user: person }));
  return Response.json({ accountId: account });
}

/** The task closes the channels and takes the access back from Google. */
export async function disconnect(
  deps: Deps,
  person: string,
  { accountId }: { accountId: string },
): Promise<Response> {
  await deps.store.calendarDisconnect(person, accountId);
  return new Response(null, { status: 204 });
}

/** Lists the calendars of every account of the person. One that fails does not stop the others. */
export async function list(deps: Deps, person: string): Promise<Response> {
  const accounts = await deps.store.calendarAccountsOf(person);
  const results = await Promise.allSettled(
    accounts.map(({ accountId, access }) =>
      refreshList(deps, person, accountId, access)
    ),
  );
  const failed = results.filter((result) => result.status === "rejected");
  for (const { reason } of failed) logError("the list of an account", reason);
  return failed.length > 0
    ? refuse(500, "failed")
    : new Response(null, { status: 204 });
}

/** Lists the calendars of an account that is connected, or marks that its access is lost. */
export async function refreshList(
  deps: Deps,
  person: string,
  account: string,
  access: string,
): Promise<void> {
  try {
    await readList(deps, person, account, access);
  } catch (error) {
    if (!(error instanceof AccessLost)) throw error;
    await deps.store.calendarAccessLost(person, account, access);
  }
}

/**
 * Decrypts a stored access. One that the key does not open, because the key changed,
 * is as lost as one that Google ended: only connecting again gives another. It is
 * logged, as it is a fault of the server and not of the person.
 */
export async function openAccess(access: string, key: string): Promise<string> {
  try {
    return await decrypt(access, key);
  } catch (error) {
    if (!(error instanceof Unreadable)) throw error;
    logError("opening a stored access", error);
    throw new AccessLost("The key does not open the access");
  }
}

/** Brings the list of calendars of an account from Google. */
async function readList(
  { store, google, key }: Deps,
  person: string,
  account: string,
  access: string,
): Promise<void> {
  const token = await google.accessToken(await openAccess(access, key));
  const calendars = await google.calendars(token);
  await store.calendarStoreList(
    person,
    account,
    await Promise.all(calendars.map(async ({ googleId, name, isPrimary }) => ({
      id: await calendarId(account, googleId),
      google_id: googleId,
      name,
      is_primary: isPrimary ? 1 as const : 0 as const,
    }))),
  );
}

/**
 * Takes back an access that is not kept. Google would take it from everyone who
 * connected the same account, so it is left alone if someone did, or if that is
 * not known.
 */
async function giveBack(
  { store, google }: Deps,
  googleId: string,
  refreshToken: string,
): Promise<void> {
  try {
    if (!await store.calendarGoogleInUse(googleId)) {
      await google.revoke(refreshToken);
    }
  } catch (error) {
    logError("taking back an access", error);
  }
}

function redirectUri({ publicUrl }: Deps): string {
  return `${publicUrl}/return`;
}
