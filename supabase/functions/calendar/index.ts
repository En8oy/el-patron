import {
  createClient,
  isAuthSessionMissingError,
  type SupabaseClient,
} from "@supabase/supabase-js";
import {
  connect,
  disconnect,
  finish,
  list,
  logError,
  refuse,
  returned,
} from "./connect.ts";
import { Google, type Hosts } from "./google.ts";
import { noticed, ticked } from "./reading.ts";
import { isKey } from "./secrets.ts";
import { type Store, supabaseStore } from "./store.ts";

export type Deps = {
  store: Store;
  google: Google;
  /** Whose session a request has, or null. */
  person(request: Request): Promise<string | null>;
  /** Encrypts the access to Google. */
  key: string;
  /** What the task of the database shows. */
  tickKey: string;
  /** Where Google reaches this function. */
  publicUrl: string;
  now(): Date;
  /** Lets a work go on after the answer. */
  background(work: Promise<void>): void;
};

/** What the runtime of Supabase adds to Deno. */
declare const EdgeRuntime: { waitUntil(work: Promise<unknown>): void };

type Env = { get(name: string): string | undefined };

/** The largest body that is read, in bytes. */
const longestBody = 10_000;

/** What a person does with their session, given the fields of the body that it needs. */
const personal: Record<
  string,
  (deps: Deps, person: string, request: Request) => Promise<Response>
> = {
  "POST connect": withFields(["returnTo"], connect),
  "POST finish": withFields(["state", "code"], finish),
  "POST disconnect": withFields(["accountId"], disconnect),
  "POST list": list,
};

export async function handle(request: Request, deps: Deps): Promise<Response> {
  const url = new URL(request.url);
  const [, name] =
    url.pathname.match(/^(?:\/functions\/v1)?\/calendar\/([a-z]+)$/) ?? [];
  const route = `${request.method} ${name}`;
  try {
    if (route === "GET return") return await returned(deps, url);
    if (route === "POST notice") return await noticed(deps, request);
    if (route === "POST tick") return await ticked(deps, request);
    if (!Object.hasOwn(personal, route)) return refuse(404, "not_found");
    const person = await deps.person(request);
    if (!person) return refuse(401, "no_session");
    return await personal[route](deps, person, request);
  } catch (error) {
    logError(route, error);
    return refuse(500, "failed");
  }
}

function withFields<Field extends string>(
  names: Field[],
  action: (
    deps: Deps,
    person: string,
    fields: Record<Field, string>,
  ) => Promise<Response>,
) {
  return async (deps: Deps, person: string, request: Request) => {
    const fields = await readFields(request, names);
    return fields
      ? await action(deps, person, fields)
      : refuse(400, "bad_request");
  };
}

/** Those fields of a JSON body, all of visible ASCII, or null if it is not what is expected. */
async function readFields<Field extends string>(
  request: Request,
  names: Field[],
): Promise<Record<Field, string> | null> {
  const text = await readBody(request);
  if (text === null) return null;
  let body;
  try {
    body = JSON.parse(text);
  } catch {
    return null;
  }
  const good = names.every((name) =>
    typeof body?.[name] === "string" && /^[!-~]+$/.test(body[name])
  );
  return good ? body : null;
}

/** The text of the body, or null if it is too long. */
async function readBody(request: Request): Promise<string | null> {
  const decoder = new TextDecoder();
  let text = "";
  let length = 0;
  for await (const chunk of request.body ?? []) {
    length += chunk.length;
    // Leaving the loop cancels the rest.
    if (length > longestBody) return null;
    text += decoder.decode(chunk, { stream: true });
  }
  return text + decoder.decode();
}

/** Asks Auth whose the token of a request is. */
export function personOf(client: SupabaseClient): Deps["person"] {
  return async (request) => {
    const [, token] =
      request.headers.get("authorization")?.match(/^Bearer (\S+)$/i) ?? [];
    // The keys of the project start so. Auth would fail with one, as if it were down.
    if (!token || token.startsWith("sb_")) return null;
    const { data, error } = await client.auth.getUser(token);
    if (!error) return data.user.id;
    // Auth gives 403 to a token that is not good. The rest is that it failed.
    if (error.status === 403 || isAuthSessionMissingError(error)) return null;
    throw error;
  };
}

/** The key that passes over the rules of access: the new one or, without it, the old one. */
export function secretKey(env: Env): string {
  let keys;
  try {
    keys = JSON.parse(env.get("SUPABASE_SECRET_KEYS") || "{}");
  } catch {
    // The error of JSON.parse would show the text.
    throw new Error("SUPABASE_SECRET_KEYS is not JSON");
  }
  return keys?.default ?? needed(env, "SUPABASE_SERVICE_ROLE_KEY");
}

/** The key that encrypts the access. A wrong one would only be noticed when someone connects. */
export function accessKey(env: Env): string {
  const key = needed(env, "CALENDAR_ACCESS_KEY");
  if (!isKey(key)) {
    throw new Error("CALENDAR_ACCESS_KEY is not 32 bytes in base64");
  }
  return key;
}

/**
 * Where the false Google of the tests is, or nothing for the real one. To give them
 * also allows a webhook without https, so a hosted one does not start with them.
 */
export function googleHosts(env: Env): Hosts | undefined {
  const text = onlyLocal(env, "GOOGLE_HOSTS");
  if (!text) return undefined;
  let hosts;
  try {
    hosts = JSON.parse(text);
  } catch {
    // Said below.
  }
  const { accounts, token, api } = hosts ?? {};
  if (!accounts || !token || !api) {
    throw new Error("GOOGLE_HOSTS is not JSON with accounts, token and api");
  }
  return { accounts, token, api };
}

/** Where Google and the browser reach this function. */
export function publicUrl(env: Env): string {
  return onlyLocal(env, "CALENDAR_PUBLIC_URL") ||
    `${needed(env, "SUPABASE_URL")}/functions/v1/calendar`;
}

/** What the hosted project must not have, where every address is https. */
function onlyLocal(env: Env, name: string): string | undefined {
  const value = env.get(name);
  if (value && needed(env, "SUPABASE_URL").startsWith("https://")) {
    throw new Error(`${name} is only for a local server`);
  }
  return value;
}

function needed(env: Env, name: string): string {
  const value = env.get(name);
  if (!value) throw new Error(`${name} is missing`);
  return value;
}

function depsFrom(env: Env): Deps {
  const url = needed(env, "SUPABASE_URL");
  const client = createClient(url, secretKey(env), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  return {
    store: supabaseStore(client),
    google: new Google({
      clientId: needed(env, "GOOGLE_CLIENT_ID"),
      clientSecret: needed(env, "GOOGLE_CLIENT_SECRET"),
      hosts: googleHosts(env),
    }),
    person: personOf(client),
    key: accessKey(env),
    tickKey: needed(env, "CALENDAR_TICK_KEY"),
    publicUrl: publicUrl(env),
    now: () => new Date(),
    background: (work) => EdgeRuntime.waitUntil(work),
  };
}

if (import.meta.main) {
  const deps = depsFrom(Deno.env);
  Deno.serve((request) => handle(request, deps));
}
