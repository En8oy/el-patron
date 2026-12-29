import { type FakeAccount, FakeGoogle } from "./fake_google.ts";
import { Google, type StoredEvent } from "./google.ts";
import type { Deps } from "./index.ts";
import type { Channel, ListedCalendar, Store } from "./store.ts";

type Connected = {
  user: string;
  account: string;
  googleId: string;
  email: string;
  access: string;
  lost: boolean;
  calendars: ListedCalendar[];
};

/** The reading of a calendar, on or off, as private.calendar_watches, with its events. */
type Watch = {
  user: string;
  account: string;
  calendar: string;
  googleId: string;
  dueAt: Date | null;
  claim: string | null;
  claimedUntil: Date | null;
  noticed: boolean;
  failures: number;
  channel: Channel & { tokenHash: string; expiresAt: Date } | null;
  events: StoredEvent[];
};

type Left = {
  id: string;
  access: string;
  googleId: string | null;
  channels: Channel[];
  triedAt: Date | null;
};

const minute = 60 * 1000;

/**
 * The database in memory, with the rules of the SQL about claims, notices, channels
 * and undos. It has no revisions, no deleted rows and no silent_since. The tests of
 * SQL try the real one.
 */
export class FakeStore implements Store {
  now = new Date("2026-12-29T12:00:00Z");
  readonly watches: Watch[] = [];
  readonly undos: Left[] = [];
  /** The methods called, in order. */
  readonly calls: (keyof Store)[] = [];
  readonly #listedAt = new Map<Connected, Date>();
  readonly logins = new Map<
    string,
    { user: string; verifier: string; returnTo: string }
  >();
  readonly connected: Connected[] = [];
  /** Methods that fail, as when the database does not answer. */
  readonly broken = new Set<keyof Store>();

  #run<T>(method: keyof Store, run: () => T): Promise<T> {
    this.calls.push(method);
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
      if (before) {
        Object.assign(before, now);
        this.#listedAt.delete(before);
      } else this.connected.push({ ...now, calendars: [] });
      for (const watch of this.#watchesOf(user, account)) {
        if (!watch.dueAt) continue;
        Object.assign(watch, { ...unclaimed, dueAt: this.now, failures: 0 });
      }
    });
  }

  calendarStoreList(
    user: string,
    account: string,
    calendars: ListedCalendar[],
  ) {
    return this.#run("calendarStoreList", () => {
      const found = this.#find(user, account);
      if (!found) return;
      found.calendars = calendars;
      this.#listedAt.set(found, this.now);
      for (const { id, google_id, is_primary } of calendars) {
        if (this.watch(user, id)) continue;
        this.watches.push({
          user,
          account,
          calendar: id,
          googleId: google_id,
          dueAt: is_primary ? this.now : null,
          ...unclaimed,
          failures: 0,
          channel: null,
          events: [],
        });
      }
      for (const watch of this.#watchesOf(user, account)) {
        if (calendars.some(({ id }) => id === watch.calendar)) continue;
        this.turnOff(user, watch.calendar);
        this.watches.splice(this.watches.indexOf(watch), 1);
      }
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
      if (found?.access !== access) return;
      found.lost = true;
      for (const watch of this.#watchesOf(user, account)) {
        Object.assign(watch, { claim: null, claimedUntil: null });
      }
    });
  }

  calendarDisconnect(user: string, account: string) {
    return this.#run("calendarDisconnect", () => {
      const found = this.#find(user, account);
      if (!found) return;
      this.connected.splice(this.connected.indexOf(found), 1);
      const watches = this.#watchesOf(user, account);
      this.#leave(
        found.access,
        watches.flatMap(({ channel }) => channel ?? []),
        found.googleId,
      );
      for (const watch of watches) {
        this.watches.splice(this.watches.indexOf(watch), 1);
      }
    });
  }

  calendarAccountsToList(limit: number) {
    return this.#run("calendarAccountsToList", () => {
      const listedAt = (one: Connected) =>
        this.#listedAt.get(one)?.getTime() ?? -Infinity;
      return this.connected
        .filter((one) =>
          !one.lost && listedAt(one) < this.now.getTime() - 24 * 60 * minute
        )
        .sort((a, b) => listedAt(a) < listedAt(b) ? -1 : 1)
        .slice(0, limit)
        .map(({ user, account, access }) => ({
          userId: user,
          accountId: account,
          access,
        }));
    });
  }

  calendarAccess(user: string, account: string) {
    return this.#run(
      "calendarAccess",
      () => this.#find(user, account)?.access ?? null,
    );
  }

  calendarClaim(limit: number, user?: string) {
    return this.#run("calendarClaim", () => {
      const due = this.watches
        .filter((watch) =>
          watch.dueAt && watch.dueAt <= this.now &&
          !this.#find(watch.user, watch.account)!.lost &&
          (!user || watch.user === user)
        )
        .sort((a, b) => a.dueAt!.getTime() - b.dueAt!.getTime());
      const ended = due.filter((watch) =>
        watch.claimedUntil && watch.claimedUntil <= this.now
      );
      for (const watch of ended.slice(0, limit)) {
        this.#fail(watch, watch.claimedUntil!.getTime() - 3 * minute);
      }
      return due
        .filter((watch) => !watch.claim && watch.dueAt! <= this.now)
        .slice(0, limit)
        .map((watch) => {
          const claim = crypto.randomUUID();
          Object.assign(watch, {
            claim,
            claimedUntil: this.#after(3),
            noticed: false,
          });
          return {
            userId: watch.user,
            calendarId: watch.calendar,
            accountId: watch.account,
            googleId: watch.googleId,
            access: this.#find(watch.user, watch.account)!.access,
            claim,
            channel: watch.channel && {
              id: watch.channel.id,
              resourceId: watch.channel.resourceId,
              expiresAt: watch.channel.expiresAt,
            },
          };
        });
    });
  }

  calendarStoreEvents(
    user: string,
    calendar: string,
    claim: string,
    events: StoredEvent[],
  ) {
    return this.#run("calendarStoreEvents", () => {
      const watch = this.watch(user, calendar);
      if (watch?.claim !== claim) return false;
      Object.assign(watch, {
        dueAt: watch.noticed ? this.now : this.#after(30),
        ...unclaimed,
        failures: 0,
        events,
      });
      return true;
    });
  }

  calendarFailed(user: string, calendar: string, claim: string) {
    return this.#run("calendarFailed", () => {
      const watch = this.watch(user, calendar);
      if (watch?.claim === claim) this.#fail(watch, this.now.getTime());
    });
  }

  calendarChannel(
    user: string,
    calendar: string,
    id: string,
    tokenHash: string,
    resourceId: string,
    expiresAt: Date,
  ) {
    return this.#run("calendarChannel", () => {
      const watch = this.watch(user, calendar);
      if (!watch?.dueAt) return false;
      if (watch.channel) this.#leaveChannel(watch);
      watch.channel = { id, tokenHash, resourceId, expiresAt };
      return true;
    });
  }

  calendarNoticed(id: string, tokenHash: string, resourceId: string) {
    return this.#run("calendarNoticed", () => {
      const watch = this.watches.find(({ channel }) =>
        channel?.id === id && channel.tokenHash === tokenHash &&
        channel.resourceId === resourceId
      );
      if (!watch) return false;
      Object.assign(watch, { dueAt: this.now, noticed: true });
      return true;
    });
  }

  calendarToUndo(limit: number) {
    return this.#run("calendarToUndo", () =>
      this.undos
        .toSorted((a, b) =>
          (a.triedAt?.getTime() ?? 0) - (b.triedAt?.getTime() ?? 0)
        )
        .slice(0, limit)
        .map((undo) => {
          undo.triedAt = this.now;
          const { id, access, googleId, channels } = undo;
          const revoke = googleId !== null &&
            !this.connected.some((one) => one.googleId === googleId);
          return { id, access, channels, revoke };
        }));
  }

  calendarUndone(id: string) {
    return this.#run("calendarUndone", () => {
      const at = this.undos.findIndex((undo) => undo.id === id);
      if (at >= 0) this.undos.splice(at, 1);
    });
  }

  watch(user: string, calendar: string): Watch | undefined {
    return this.watches.find((one) =>
      one.user === user && one.calendar === calendar
    );
  }

  /** The person turns a calendar on. */
  turnOn(user: string, calendar: string) {
    this.watch(user, calendar)!.dueAt ??= this.now;
  }

  /** The person turns a calendar off. */
  turnOff(user: string, calendar: string) {
    const watch = this.watch(user, calendar)!;
    if (watch.channel) this.#leaveChannel(watch);
    Object.assign(watch, {
      dueAt: null,
      ...unclaimed,
      failures: 0,
      channel: null,
      events: [],
    });
  }

  #watchesOf(user: string, account: string): Watch[] {
    return this.watches.filter((one) =>
      one.user === user && one.account === account
    );
  }

  #after(minutes: number): Date {
    return new Date(this.now.getTime() + minutes * minute);
  }

  #fail(watch: Watch, since: number) {
    const wait = Math.min(30, 2 ** watch.failures) * minute;
    Object.assign(watch, {
      dueAt: watch.noticed ? this.now : new Date(since + wait),
      ...unclaimed,
      failures: watch.failures + 1,
    });
  }

  #leaveChannel({ user, account, channel }: Watch) {
    this.#leave(this.#find(user, account)!.access, [channel!]);
  }

  #leave(access: string, channels: Channel[], googleId: string | null = null) {
    this.undos.push({
      id: crypto.randomUUID(),
      access,
      googleId,
      channels: channels.map(({ id, resourceId }) => ({ id, resourceId })),
      triedAt: null,
    });
  }
}

const unclaimed = { claim: null, claimedUntil: null, noticed: false };

export const publicUrl = "https://server.example/functions/v1/calendar";

/** A server with a false Google and a database in memory. The session of a person is their name. */
export function start() {
  const fake = new FakeGoogle();
  const store = new FakeStore();
  const { clientId, clientSecret } = fake;
  const works: Promise<void>[] = [];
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
    now: () => store.now,
    background: (work) => void works.push(work),
  };
  const account: FakeAccount = {
    sub: "1234",
    email: "ana@example.com",
    calendars: [
      { id: "ana@example.com", primary: true, events: [] },
      { id: "work", summary: "Work", events: [] },
    ],
  };
  /** Waits for what goes on after answering. */
  const settled = async () => {
    while (works.length > 0) await works.shift();
  };
  return { fake, store, deps, account, settled };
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
