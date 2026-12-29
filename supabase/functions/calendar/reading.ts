import { logError, openAccess, refreshList, refuse } from "./connect.ts";
import { AccessLost, type Google, NoPush } from "./google.ts";
import type { Deps } from "./index.ts";
import { hash, randomToken, sameSecret } from "./secrets.ts";
import type { Channel, ClaimedCalendar, Undo } from "./store.ts";

const day = 24 * 60 * 60 * 1000;
/** How long it goes on claiming. The runtime stops a worker at 150 seconds. */
const claimingTime = 100 * 1000;
/** The most that is taken at once of each thing to do. */
const batch = 20;
const atOnce = 4;

/** Google says that something changed. The answer is the same if the channel is not known. */
export async function noticed(deps: Deps, request: Request): Promise<Response> {
  const { headers } = request;
  const channel = headers.get("x-goog-channel-id");
  const token = headers.get("x-goog-channel-token");
  const resource = headers.get("x-goog-resource-id");
  // The first one only says that the channel is open.
  const isChange = headers.get("x-goog-resource-state") !== "sync";
  if (
    isChange && channel && token && resource &&
    await deps.store.calendarNoticed(channel, await hash(token), resource)
  ) deps.background(runDue(deps));
  return new Response();
}

/** The database asks to do what is due. */
export async function ticked(deps: Deps, request: Request): Promise<Response> {
  const key = request.headers.get("x-calendar-key") ?? "";
  if (!await sameSecret(key, deps.tickKey)) return refuse(401, "no_key");
  deps.background(runTask(deps));
  return new Response();
}

/**
 * Reads the calendars that are due, of everyone or of one person. It never
 * throws: what fails is logged, and tried again another time.
 */
export async function runDue(
  deps: Deps,
  { user }: { user?: string } = {},
): Promise<void> {
  await attempt("reading what is due", () => readDue(deps, user));
}

/** Reads what is due, lists the accounts of a day ago and does the undos. It never throws either. */
export async function runTask(deps: Deps): Promise<void> {
  const { store } = deps;
  await runDue(deps);
  await attempt("listing the accounts", async () => {
    const accounts = await store.calendarAccountsToList(batch);
    await each(
      "the list of an account",
      accounts,
      ({ userId, accountId, access }) =>
        refreshList(deps, userId, accountId, access),
    );
  });
  await attempt("undoing in Google", async () => {
    const undos = await store.calendarToUndo(batch);
    // Taking an access back leaves the others of that account without theirs,
    // which they may need to stop a channel.
    for (const revoke of [false, true]) {
      await each(
        "undoing in Google",
        undos.filter((one) => one.revoke === revoke),
        (one) => undo(deps, one),
      );
    }
  });
}

/** Claims again after reading, as a notice that came meanwhile starts no other reading. */
async function readDue(deps: Deps, user?: string): Promise<void> {
  const until = deps.now().getTime() + claimingTime;
  while (deps.now().getTime() < until) {
    const claimed = await deps.store.calendarClaim(batch, user);
    if (claimed.length === 0) return;
    await readClaimed(deps, claimed);
  }
}

async function readClaimed(
  deps: Deps,
  claimed: ClaimedCalendar[],
): Promise<void> {
  const { store } = deps;
  // By the encrypted access. The calendars of an account share a new token.
  const tokens = new Map<string, Promise<string>>();
  const lost = new Set<string>();
  await each("the reading of a calendar", claimed, async (calendar) => {
    const { userId, calendarId, accountId, access, claim } = calendar;
    if (lost.has(access)) return;
    try {
      let token = tokens.get(access);
      if (!token) tokens.set(access, token = newToken(deps, access));
      await read(deps, calendar, await token);
    } catch (error) {
      if (!(error instanceof AccessLost)) {
        await store.calendarFailed(userId, calendarId, claim);
        throw error;
      }
      if (lost.has(access)) return;
      lost.add(access);
      await store.calendarAccessLost(userId, accountId, access);
    }
  });
}

/** Stores the window of a calendar, and opens its channel if it needs one. */
async function read(
  deps: Deps,
  calendar: ClaimedCalendar,
  token: string,
): Promise<void> {
  const { userId, calendarId, googleId, claim, channel } = calendar;
  const now = deps.now().getTime();
  const events = await deps.google.events(
    token,
    googleId,
    calendarId,
    new Date(now - 2 * day),
    new Date(now + 30 * day),
  );
  const stored = await deps.store.calendarStoreEvents(
    userId,
    calendarId,
    claim,
    events,
  );
  // False: another reading, or the person, made this one old.
  if (!stored || (channel && channel.expiresAt.getTime() >= now + day)) return;
  try {
    await openChannel(deps, calendar, token);
  } catch (error) {
    // The events are stored, and the next reading tries again.
    if (!(error instanceof NoPush)) logError("opening a channel", error);
  }
}

/** The channel that it replaces is left in the undos. */
async function openChannel(
  { store, google, publicUrl }: Deps,
  { userId, calendarId, googleId }: ClaimedCalendar,
  token: string,
): Promise<void> {
  const address = `${publicUrl}/notice`;
  if (!google.admits(address)) return;
  const id = crypto.randomUUID();
  const secret = randomToken();
  const { resourceId, expiresAt } = await google.watch(token, googleId, {
    id,
    token: secret,
    address,
  });
  const kept = await store.calendarChannel(
    userId,
    calendarId,
    id,
    await hash(secret),
    resourceId,
    expiresAt,
  );
  if (kept) return;
  await attempt(
    "stopping a channel that is not wanted",
    () => google.stop(token, id, resourceId),
  );
}

/**
 * An access is taken back even if a channel could not be stopped: it expires.
 * If there is no access to take back, that channel is left for the next time.
 */
async function undo(
  deps: Deps,
  { id, access, channels, revoke }: Undo,
): Promise<void> {
  const { store, google, key } = deps;
  let refreshToken: string;
  try {
    refreshToken = await openAccess(access, key);
  } catch (error) {
    // Without it nothing can be stopped or taken back, now or later.
    if (error instanceof AccessLost) return await store.calendarUndone(id);
    throw error;
  }
  if (channels.length > 0) {
    let token = "";
    let failure: unknown = null;
    try {
      token = await google.accessToken(refreshToken);
    } catch (error) {
      // Google has already ended it, so nothing is left to stop or take back.
      if (error instanceof AccessLost) return await store.calendarUndone(id);
      failure = error;
    }
    failure ??= await stopChannels(google, token, channels);
    if (failure && !revoke) throw failure;
    if (failure && !(failure instanceof AccessLost)) {
      logError("stopping a channel", failure);
    }
  }
  if (revoke) await google.revoke(refreshToken);
  await store.calendarUndone(id);
}

/** Tries them all. Gives the first error, or null. */
async function stopChannels(
  google: Google,
  token: string,
  channels: Channel[],
): Promise<unknown> {
  const errors: unknown[] = [];
  for (const { id, resourceId } of channels) {
    try {
      await google.stop(token, id, resourceId);
    } catch (error) {
      errors.push(error);
    }
  }
  return errors[0] ?? null;
}

async function newToken({ google, key }: Deps, access: string) {
  return await google.accessToken(await openAccess(access, key));
}

/** Does something with each one, a few at a time. One that fails is logged, and the others go on. */
async function each<Item>(
  what: string,
  items: Item[],
  action: (item: Item) => Promise<void>,
): Promise<void> {
  const left = items.values();
  await Promise.all(Array.from({ length: atOnce }, async () => {
    for (const item of left) await attempt(what, () => action(item));
  }));
}

async function attempt(
  what: string,
  action: () => Promise<void>,
): Promise<void> {
  try {
    await action();
  } catch (error) {
    logError(what, error);
  }
}
