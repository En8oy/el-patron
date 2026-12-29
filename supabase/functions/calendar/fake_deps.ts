import { type FakeAccount, FakeGoogle } from "./fake_google.ts";
import { Google } from "./google.ts";
import type { Deps } from "./index.ts";
import type { ListedCalendar, Store } from "./store.ts";

type Connected = {
  user: string;
  account: string;
  googleId: string;
  email: string;
  access: string;
  lost: boolean;
  calendars: ListedCalendar[];
};

/** The database in memory: what connecting uses. The tests of SQL try the real one. */
export class FakeStore implements Store {
  readonly logins = new Map<
    string,
    { user: string; verifier: string; returnTo: string }
  >();
  readonly connected: Connected[] = [];
  /** Methods that fail, as when the database does not answer. */
  readonly broken = new Set<keyof Store>();

  #run<T>(method: keyof Store, run: () => T): Promise<T> {
    return this.broken.has(method)
      ? Promise.reject(new Error(`${method} is broken`))
      : Promise.resolve(run());
  }

  #find(user: string, account: string): Connected | undefined {
    return this.connected.find((one) =>
      one.user === user && one.account === account
    );
  }

  calendarBegin(
    user: string,
    stateHash: string,
    verifier: string,
    returnTo: string,
  ) {
    return this.#run("calendarBegin", () => {
      this.logins.set(stateHash, { user, verifier, returnTo });
    });
  }

  calendarReturnTo(stateHash: string) {
    return this.#run(
      "calendarReturnTo",
      () => this.logins.get(stateHash)?.returnTo ?? null,
    );
  }

  calendarTakeLogin(user: string, stateHash: string) {
    return this.#run("calendarTakeLogin", () => {
      const login = this.logins.get(stateHash);
      if (login?.user !== user) return null;
      this.logins.delete(stateHash);
      return login.verifier;
    });
  }

  calendarConnected(
    user: string,
    account: string,
    googleId: string,
    email: string,
    access: string,
  ) {
    return this.#run("calendarConnected", () => {
      const before = this.#find(user, account);
      const now = { user, account, googleId, email, access, lost: false };
      if (before) Object.assign(before, now);
      else this.connected.push({ ...now, calendars: [] });
    });
  }

  calendarStoreList(
    user: string,
    account: string,
    calendars: ListedCalendar[],
  ) {
    return this.#run("calendarStoreList", () => {
      const found = this.#find(user, account);
      if (found) found.calendars = calendars;
    });
  }

  calendarAccountsOf(user: string) {
    return this.#run(
      "calendarAccountsOf",
      () =>
        this.connected.filter((one) => one.user === user && !one.lost)
          .map(({ account, access }) => ({ accountId: account, access })),
    );
  }

  calendarGoogleInUse(googleId: string) {
    return this.#run(
      "calendarGoogleInUse",
      () => this.connected.some((one) => one.googleId === googleId),
    );
  }

  calendarAccessLost(user: string, account: string, access: string) {
    return this.#run("calendarAccessLost", () => {
      const found = this.#find(user, account);
      if (found?.access === access) found.lost = true;
    });
  }

  calendarDisconnect(user: string, account: string) {
    return this.#run("calendarDisconnect", () => {
      const found = this.#find(user, account);
      if (found) this.connected.splice(this.connected.indexOf(found), 1);
    });
  }

  calendarAccountsToList = unused;
  calendarAccess = unused;
  calendarClaim = unused;
  calendarStoreEvents = unused;
  calendarFailed = unused;
  calendarChannel = unused;
  calendarNoticed = unused;
  calendarToUndo = unused;
  calendarUndone = unused;
}

function unused(): never {
  throw new Error("Connecting does not use this");
}

export const publicUrl = "https://server.example/functions/v1/calendar";

/** A server with a false Google and a database in memory. The session of a person is their name. */
export function start() {
  const fake = new FakeGoogle();
  const store = new FakeStore();
  const { clientId, clientSecret } = fake;
  const deps: Deps = {
    store,
    google: new Google({ clientId, clientSecret, fetch: fake.fetch }),
    person: (request) =>
      Promise.resolve(
        request.headers.get("authorization")?.replace("Bearer ", "") ?? null,
      ),
    key: btoa("k".repeat(32)),
    tickKey: "tick-key",
    publicUrl,
    now: () => new Date("2026-12-29T12:00:00Z"),
  };
  const account: FakeAccount = {
    sub: "1234",
    email: "ana@example.com",
    calendars: [
      { id: "ana@example.com", primary: true, events: [] },
      { id: "work", summary: "Work", events: [] },
    ],
  };
  return { fake, store, deps, account };
}

/** Runs something and gives what it wrote in the log. */
export async function logged(run: () => Promise<unknown>): Promise<string[]> {
  const lines: string[] = [];
  const methods = ["log", "info", "warn", "error", "debug"] as const;
  const before = methods.map((method) => console[method]);
  for (const method of methods) {
    console[method] = (...what: unknown[]) =>
      lines.push(what.map((one) => Deno.inspect(one)).join(" "));
  }
  try {
    await run();
  } finally {
    methods.forEach((method, i) => console[method] = before[i]);
  }
  return lines;
}
