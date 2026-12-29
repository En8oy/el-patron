import { assert, assertEquals, assertNotEquals } from "@std/assert";
import { logged, publicUrl, start } from "./fake_deps.ts";
import { type FakeAccount, refusal } from "./fake_google.ts";
import { Google } from "./google.ts";
import { handle } from "./index.ts";
import { runDue, runTask } from "./reading.ts";
import {
  accountId,
  calendarId,
  challenge,
  decrypt,
  encrypt,
  hash,
} from "./secrets.ts";

type Server = ReturnType<typeof start>;

const minute = 60 * 1000;
const day = 24 * 60 * minute;

function event(id: string, hour: number, summary = id) {
  const at = (h: number) => ({
    dateTime: `2026-12-30T${`${h}`.padStart(2, "0")}:00:00Z`,
  });
  return { id, summary, start: at(hour), end: at(hour + 1) };
}

/** Connects a person as /finish does. Gives the ids of the calendars of here. */
async function connect(
  { deps, fake, store }: Server,
  person: string,
  account: FakeAccount,
) {
  const page = deps.google.pageUrl({
    state: "s",
    challenge: await challenge("v"),
    redirectUri: `${publicUrl}/return`,
  });
  const code = fake.accept(page, account).searchParams.get("code")!;
  const { refreshToken } = await deps.google.exchange(
    code,
    "v",
    `${publicUrl}/return`,
  );
  const id = await accountId(account.sub);
  await store.calendarConnected(
    person,
    id,
    account.sub,
    account.email,
    await encrypt(refreshToken, deps.key),
  );
  const calendars = await Promise.all(
    account.calendars.map(async (one) => ({
      id: await calendarId(id, one.id),
      google_id: one.id,
      name: one.summary ?? one.id,
      is_primary: one.primary ? 1 as const : 0 as const,
    })),
  );
  await store.calendarStoreList(person, id, calendars);
  fake.requests.length = 0;
  store.calls.length = 0;
  return { account: id, calendars: calendars.map((one) => one.id) };
}

/** A person with a connected account, whose main calendar is due. */
async function begin() {
  const server = start();
  const { account, calendars: [main, work] } = await connect(
    server,
    "ana",
    server.account,
  );
  return { ...server, server, accountId: account, main, work };
}

function count(server: Server, end: string): number {
  return server.fake.requests.filter(({ url }) => url.pathname.endsWith(end))
    .length;
}

function names(server: Server, calendar: string, person = "ana") {
  return server.store.watch(person, calendar)!.events.map((one) => one.name);
}

function calls(server: Server, method: Server["store"]["calls"][number]) {
  return server.store.calls.filter((one) => one === method).length;
}

/** What Google sends when the calendar of a channel changed. */
function notice(server: Server, changes: Record<string, string> = {}) {
  const [channel] = server.fake.channels.values();
  return handle(
    new Request(`${publicUrl}/notice`, {
      method: "POST",
      headers: {
        "x-goog-channel-id": channel.id,
        "x-goog-channel-token": channel.token,
        "x-goog-resource-id": channel.resourceId,
        "x-goog-resource-state": "exists",
        ...changes,
      },
    }),
    server.deps,
  );
}

function tick({ deps }: Server, key?: string) {
  return handle(
    new Request(`${publicUrl}/tick`, {
      method: "POST",
      headers: key === undefined ? {} : { "x-calendar-key": key },
    }),
    deps,
  );
}

Deno.test("what is due is read in its window, and its channel opened", async () => {
  const { server, store, fake, account, main, work } = await begin();
  account.calendars[0].events = [event("a", 10)];
  await runDue(server.deps);

  assertEquals(names(server, main), ["a"]);
  assertEquals(
    store.watch("ana", main)!.dueAt,
    new Date(store.now.getTime() + 30 * minute),
  );
  const { url } = fake.requests.find(({ url }) =>
    url.pathname.endsWith("/events")
  )!;
  assertEquals(url.searchParams.get("timeMin"), "2026-12-27T12:00:00.000Z");
  assertEquals(url.searchParams.get("timeMax"), "2027-01-28T12:00:00.000Z");

  const [channel, ...others] = fake.channels.values();
  assertEquals(others, []);
  assertEquals(channel.calendar, "ana@example.com");
  assertEquals(channel.address, `${publicUrl}/notice`);
  assertEquals(store.watch("ana", main)!.channel, {
    id: channel.id,
    tokenHash: await hash(channel.token),
    resourceId: channel.resourceId,
    expiresAt: new Date(channel.expiration),
  });
  // The other one is off.
  assertEquals(store.watch("ana", work)!.channel, null);

  fake.requests.length = 0;
  await runDue(server.deps);
  assertEquals(fake.requests, []);
});

Deno.test("a moved, a cancelled and a new event end as in Google", async () => {
  const { server, store, account, main, settled } = await begin();
  const [calendar] = account.calendars;
  calendar.events = [event("moved", 10), event("gone", 11), event("same", 12)];
  await runDue(server.deps);
  calendar.events = [
    event("moved", 15),
    { ...event("gone", 11), status: "cancelled" },
    event("same", 12),
    event("new", 13),
  ];
  assertEquals((await notice(server)).status, 200);
  await settled();
  assertEquals(
    store.watch("ana", main)!.events.map((one) => [one.name, one.starts_at]),
    [
      ["moved", "2026-12-30T15:00:00.000Z"],
      ["same", "2026-12-30T12:00:00.000Z"],
      ["new", "2026-12-30T13:00:00.000Z"],
    ],
  );
  // The channel is still good.
  assertEquals(count(server, "/watch"), 1);
});

Deno.test("a notice is answered before reading", async () => {
  const { server, fake, settled } = await begin();
  await runDue(server.deps);
  let answered = false;
  let go = () => {};
  const wait = new Promise<void>((resolve) => go = resolve);
  fake.instead = async () => {
    await wait;
    assert(answered);
    return undefined;
  };
  assertEquals((await notice(server)).status, 200);
  answered = true;
  go();
  await settled();
  assertEquals(count(server, "/events"), 2);
});

Deno.test("a notice that is not known answers the same, and reads nothing", async () => {
  const { server, store, fake, settled } = await begin();
  await runDue(server.deps);
  fake.requests.length = 0;
  store.calls.length = 0;
  for (
    const changes of [
      { "x-goog-channel-id": "other" },
      { "x-goog-channel-token": "other" },
      { "x-goog-channel-token": "" },
      { "x-goog-resource-id": "other" },
    ] as Record<string, string>[]
  ) {
    const answer = await notice(server, changes);
    assertEquals(answer.status, 200);
    assertEquals(await answer.text(), "");
  }
  const bare = await handle(
    new Request(`${publicUrl}/notice`, { method: "POST" }),
    server.deps,
  );
  assertEquals(bare.status, 200);
  await settled();
  assertEquals(fake.requests, []);
  assertEquals(calls(server, "calendarClaim"), 0);
});

Deno.test("the first notice of a channel looks nothing up", async () => {
  const { server, store, fake, settled } = await begin();
  await runDue(server.deps);
  fake.requests.length = 0;
  store.calls.length = 0;
  const answer = await notice(server, { "x-goog-resource-state": "sync" });
  assertEquals(answer.status, 200);
  await settled();
  assertEquals(fake.requests, []);
  assertEquals(store.calls, []);
});

Deno.test("a notice that could not be kept is a failure, so that Google repeats it", async () => {
  const { server, store } = await begin();
  await runDue(server.deps);
  store.broken.add("calendarNoticed");
  await logged(async () => {
    assertEquals((await notice(server)).status, 500);
  });
});

Deno.test("the task needs its key", async () => {
  const { server, store, fake, main, settled } = await begin();
  for (const key of [undefined, "", "tick-ke", "tick-key2", "tick-kez"]) {
    const answer = await tick(server, key);
    assertEquals(answer.status, 401);
    assertEquals(await answer.json(), { error: "no_key" });
  }
  await settled();
  assertEquals(store.calls, []);
  assertEquals(fake.requests, []);

  assertEquals((await tick(server, "tick-key")).status, 200);
  await settled();
  assert(store.watch("ana", main)!.channel);
});

Deno.test("only the task lists the accounts and undoes", async () => {
  const { server, store, settled } = await begin();
  await runDue(server.deps);
  store.calls.length = 0;
  assertEquals((await notice(server)).status, 200);
  await settled();
  assertEquals(calls(server, "calendarStoreEvents"), 1);
  assertEquals(calls(server, "calendarAccountsToList"), 0);
  assertEquals(calls(server, "calendarToUndo"), 0);

  assertEquals((await tick(server, "tick-key")).status, 200);
  await settled();
  assertEquals(calls(server, "calendarAccountsToList"), 1);
  assertEquals(calls(server, "calendarToUndo"), 1);
});

Deno.test("every page is stored, and a failure in the second stores nothing", async () => {
  const { server, store, fake, account, main } = await begin();
  account.calendars[0].events = [event("a", 1), event("b", 2), event("c", 3)];
  fake.pageSize = 2;
  await runDue(server.deps);
  assertEquals(names(server, main), ["a", "b", "c"]);

  store.now = new Date(store.now.getTime() + 30 * minute);
  store.calls.length = 0;
  account.calendars[0].events = [event("d", 4), event("e", 5), event("f", 6)];
  fake.instead = (url) =>
    url.searchParams.has("pageToken")
      ? refusal(500, "backendError")
      : undefined;
  await logged(() => runDue(server.deps));
  assertEquals(names(server, main), ["a", "b", "c"]);
  assertEquals(calls(server, "calendarFailed"), 1);
  assertEquals(calls(server, "calendarStoreEvents"), 0);
  assertEquals(
    store.watch("ana", main)!.dueAt,
    new Date(store.now.getTime() + minute),
  );
});

Deno.test("a calendar that fails does not stop the others", async () => {
  const { server, store, fake, account, main, work } = await begin();
  store.turnOn("ana", work);
  account.calendars[1].events = [event("a", 1)];
  fake.instead = (url) =>
    url.pathname.includes("ana%40example.com")
      ? refusal(500, "backendError")
      : undefined;
  const lines = await logged(() => runDue(server.deps));
  assertEquals(lines.length, 1);
  assertEquals(names(server, work), ["a"]);
  assertEquals(store.watch("ana", main)!.failures, 1);
  assertEquals(store.watch("ana", work)!.failures, 0);
});

Deno.test("an access that is lost is said once, and opens no channel", async () => {
  const { server, store, fake, account, main, work } = await begin();
  account.calendars[0].events = [event("a", 1)];
  await runDue(server.deps);
  store.turnOn("ana", work);
  store.now = new Date(store.now.getTime() + 30 * minute);
  store.calls.length = 0;
  fake.requests.length = 0;
  await server.deps.google.revoke(
    await decrypt(store.connected[0].access, server.deps.key),
  );
  assertEquals(await logged(() => runDue(server.deps)), []);
  assertEquals(calls(server, "calendarAccessLost"), 1);
  assertEquals(calls(server, "calendarFailed"), 0);
  assertEquals(store.connected[0].lost, true);
  assertEquals(count(server, "/watch"), 0);
  // The events stay.
  assertEquals(names(server, main), ["a"]);
});

Deno.test("an access that is lost while reading is said once too", async () => {
  const { server, store, fake, work } = await begin();
  store.turnOn("ana", work);
  fake.instead = (url) =>
    url.pathname.endsWith("/events") ? refusal(401, "authError") : undefined;
  await runDue(server.deps);
  assertEquals(calls(server, "calendarAccessLost"), 1);
  assertEquals(count(server, "/watch"), 0);
});

Deno.test("an access that the key does not open is lost, and said once", async () => {
  for (const what of ["reading", "list"]) {
    const { server, store, fake, deps, work } = await begin();
    store.turnOn("ana", work);
    if (what === "list") {
      for (const watch of store.watches) watch.dueAt = null;
      store.now = new Date(store.now.getTime() + day + 1);
    }
    deps.key = btoa("n".repeat(32));
    const lines = await logged(() => runTask(deps));
    assertEquals(lines.length, 1, what);
    assertEquals(store.connected[0].lost, true);
    assertEquals(calls(server, "calendarAccessLost"), 1);
    assertEquals(calls(server, "calendarFailed"), 0);
    assertEquals(fake.requests, []);
    // It is not tried again.
    assertEquals(await logged(() => runTask(deps)), []);
  }
});

Deno.test("a late loss does not undo a new connection", async () => {
  const { server, store, fake, account, main } = await begin();
  let again = false;
  fake.instead = async (url) => {
    if (again || !url.pathname.endsWith("/events")) return undefined;
    again = true;
    await connect(server, "ana", account);
    return refusal(401, "authError");
  };
  account.calendars[0].events = [event("a", 1)];
  await runDue(server.deps);
  assertEquals(store.connected[0].lost, false);
  assertEquals(names(server, main), ["a"]);
});

Deno.test("a calendar without notices is not a failure", async () => {
  const { server, store, account, main } = await begin();
  account.calendars[0].noPush = true;
  account.calendars[0].events = [event("a", 1)];
  assertEquals(await logged(() => runDue(server.deps)), []);
  assertEquals(names(server, main), ["a"]);
  assertEquals(calls(server, "calendarFailed"), 0);
  assertEquals(store.watch("ana", main)!.channel, null);
});

Deno.test("a channel that does not open is tried at the next reading", async () => {
  const { server, store, fake, account, main } = await begin();
  account.calendars[0].events = [event("a", 1)];
  // A 401 here is not known to be of the access.
  for (const status of [500, 401]) {
    fake.instead = (url) =>
      url.pathname.endsWith("/watch") ? refusal(status, "other") : undefined;
    const lines = await logged(() => runDue(server.deps));
    assertEquals(lines.length, 1);
    assertEquals(names(server, main), ["a"]);
    assertEquals(calls(server, "calendarFailed"), 0);
    assertEquals(store.connected[0].lost, false);
    store.now = new Date(store.now.getTime() + 30 * minute);
  }
  fake.instead = undefined;
  await runDue(server.deps);
  assertEquals(
    store.watch("ana", main)!.channel?.id,
    [
      ...fake.channels.keys(),
    ][0],
  );
});

Deno.test("a notice during a reading makes a second one", async () => {
  const { server, store, fake, account, main, settled } = await begin();
  const [calendar] = account.calendars;
  calendar.events = [event("a", 1)];
  await runDue(server.deps);
  store.now = new Date(store.now.getTime() + 30 * minute);
  fake.requests.length = 0;
  let sent = false;
  fake.instead = async (url) => {
    if (sent || !url.pathname.endsWith("/events")) return undefined;
    sent = true;
    // Google answers what was before the change.
    const before = Response.json({ items: calendar.events });
    calendar.events = [event("a", 5)];
    assertEquals((await notice(server)).status, 200);
    // Its own run finds the calendar claimed.
    await settled();
    assertEquals(count(server, "/events"), 1);
    return before;
  };
  await runDue(server.deps);
  assertEquals(count(server, "/events"), 2);
  assertEquals(
    store.watch("ana", main)!.events[0].starts_at,
    "2026-12-30T05:00:00.000Z",
  );
});

Deno.test("a channel is replaced a day before it expires, and the old one stopped once", async () => {
  const { server, store, fake, main } = await begin();
  await runTask(server.deps);
  const old = store.watch("ana", main)!.channel!;

  old.expiresAt = new Date(store.now.getTime() + 30 * minute + day);
  store.now = new Date(store.now.getTime() + 30 * minute);
  await runTask(server.deps);
  assertEquals(store.watch("ana", main)!.channel, old);

  store.now = new Date(store.now.getTime() + 30 * minute);
  fake.requests.length = 0;
  await runTask(server.deps);
  const { id } = store.watch("ana", main)!.channel!;
  assertNotEquals(id, old.id);
  assertEquals([...fake.channels.keys()], [id]);
  assertEquals(store.undos, []);
  assertEquals(count(server, "/channels/stop"), 1);
  const order = fake.requests.map(({ url }) => url.pathname.split("/").at(-1));
  assert(order.indexOf("watch") < order.indexOf("stop"));
});

Deno.test("what changed during the reading leaves it without effect", async () => {
  for (const change of ["off", "disconnected"]) {
    const { server, store, fake, account, accountId, main } = await begin();
    account.calendars[0].events = [event("a", 1)];
    fake.instead = async (url) => {
      if (!url.pathname.endsWith("/events")) return undefined;
      if (change === "off") store.turnOff("ana", main);
      else await store.calendarDisconnect("ana", accountId);
      return undefined;
    };
    assertEquals(await logged(() => runDue(server.deps)), []);
    assertEquals(store.watch("ana", main)?.events ?? [], []);
    assertEquals(count(server, "/watch"), 0);
  }
});

Deno.test("a channel that is no longer wanted is stopped by who opened it", async () => {
  const { server, store, fake, main } = await begin();
  let stops = true;
  fake.instead = (url) => {
    if (url.pathname.endsWith("/watch")) store.turnOff("ana", main);
    return url.pathname.endsWith("/stop") && !stops
      ? refusal(500, "backendError")
      : undefined;
  };
  assertEquals(await logged(() => runDue(server.deps)), []);
  assertEquals(count(server, "/watch"), 1);
  assertEquals(fake.channels.size, 0);

  // If it cannot be, it expires by itself.
  stops = false;
  store.turnOn("ana", main);
  const lines = await logged(() => runDue(server.deps));
  assertEquals(lines.length, 1);
  assertEquals(calls(server, "calendarFailed"), 0);
  assertEquals(fake.channels.size, 1);
});

Deno.test("without https, only a false Google gets channels", async () => {
  const { server, store, fake, deps, main } = await begin();
  deps.publicUrl = "http://127.0.0.1:54321/functions/v1/calendar";
  assertEquals(await logged(() => runDue(deps)), []);
  assertEquals(calls(server, "calendarStoreEvents"), 1);
  assertEquals(count(server, "/watch"), 0);

  deps.google = new Google({
    clientId: fake.clientId,
    clientSecret: fake.clientSecret,
    fetch: fake.fetch,
    hosts: {
      accounts: "http://google.test",
      token: "http://google.test",
      api: "http://google.test",
    },
  });
  store.now = new Date(store.now.getTime() + 30 * minute);
  await runDue(deps);
  assert(store.watch("ana", main)!.channel);
});

Deno.test("it reads four at a time, and goes on until nothing is due", async () => {
  const server = start();
  const { fake, store, deps } = server;
  const { calendars } = await connect(server, "ana", {
    sub: "1",
    email: "ana@example.com",
    calendars: Array.from({ length: 25 }, (_, i) => ({
      id: `c${i}`,
      events: [event(`e${i}`, 1)],
    })),
  });
  for (const id of calendars) store.turnOn("ana", id);
  let running = 0;
  let most = 0;
  fake.instead = async (url) => {
    if (!url.pathname.endsWith("/events")) return undefined;
    most = Math.max(most, ++running);
    await new Promise((resolve) => setTimeout(resolve, 1));
    running--;
    return undefined;
  };
  await runDue(deps);
  assertEquals(most, 4);
  assertEquals(
    calendars.map((id) => names(server, id)[0]),
    [
      ...calendars.keys(),
    ].map((i) => `e${i}`),
  );
  assertEquals(calls(server, "calendarClaim"), 3);
});

Deno.test("after 100 seconds it claims no more, but does the rest", async () => {
  for (const [seconds, claims] of [[99, 2], [100, 1]]) {
    const { server, store, fake } = await begin();
    fake.instead = (url) => {
      if (url.pathname.endsWith("/events")) {
        store.now = new Date(store.now.getTime() + seconds * 1000);
      }
      return undefined;
    };
    await runTask(server.deps);
    assertEquals(calls(server, "calendarClaim"), claims);
    assertEquals(calls(server, "calendarStoreEvents"), 1);
    assertEquals(calls(server, "calendarAccountsToList"), 1);
    assertEquals(calls(server, "calendarToUndo"), 1);
  }
});

Deno.test("with a person, only their calendars are read", async () => {
  const { server, store, account, main } = await begin();
  await connect(server, "luis", { ...account, sub: "5678" });
  await runDue(server.deps, { user: "ana" });
  assert(store.watch("ana", main)!.channel);
  assertEquals(
    store.watches.filter(({ user, channel }) => user === "luis" && channel),
    [],
  );
});

Deno.test("the lists of a day ago are read again", async () => {
  const { server, store, account, accountId } = await begin();
  account.calendars.push({ id: "new", summary: "New", events: [] });
  await runTask(server.deps);
  assertEquals(store.connected[0].calendars.length, 2);
  store.now = new Date(store.now.getTime() + day + 1);
  await runTask(server.deps);
  assertEquals(store.connected[0].calendars.length, 3);
  assert(store.watch("ana", await calendarId(accountId, "new")));
});

Deno.test("a list that fails, or an access that is lost, does not stop the others", async () => {
  const { server, store, fake, deps, account } = await begin();
  await connect(server, "luis", { ...account, sub: "2" });
  const eva = { ...account, sub: "3", calendars: [...account.calendars] };
  await connect(server, "eva", eva);
  for (const watch of store.watches) watch.dueAt = null;
  eva.calendars.pop();
  await deps.google.revoke(await decrypt(store.connected[0].access, deps.key));
  store.now = new Date(store.now.getTime() + day + 1);
  let failed = false;
  fake.instead = (url) => {
    if (failed || !url.pathname.endsWith("/calendarList")) return undefined;
    failed = true;
    return refusal(500, "backendError");
  };
  const lines = await logged(() => runTask(deps));
  assertEquals(lines.length, 1);
  assertEquals(store.connected.map(({ lost }) => lost), [true, false, false]);
  await runTask(deps);
  assertEquals(store.connected[2].calendars.length, 1);
});

Deno.test("disconnecting stops the channels, and then takes the access back", async () => {
  const { server, store, fake, accountId } = await begin();
  await runTask(server.deps);
  await store.calendarDisconnect("ana", accountId);
  fake.requests.length = 0;
  await runTask(server.deps);
  assertEquals(fake.requests.map(({ url }) => url.pathname), [
    "/token",
    "/calendar/v3/channels/stop",
    "/revoke",
  ]);
  assertEquals(fake.channels.size, 0);
  assertEquals(fake.revoked.length, 1);
  assertEquals(store.undos, []);
});

Deno.test("an access that someone else uses is not taken back", async () => {
  const { server, store, fake, account, accountId } = await begin();
  await connect(server, "luis", account);
  await runTask(server.deps);
  assertEquals(fake.channels.size, 2);
  await store.calendarDisconnect("ana", accountId);
  await runTask(server.deps);
  assertEquals(fake.revoked, []);
  assertEquals(fake.channels.size, 1);
  assertEquals(store.undos, []);
});

Deno.test("an access that could not be taken back stays for the next time, and the others go on", async () => {
  const { server, store, fake, account, accountId } = await begin();
  const other = await connect(server, "luis", { ...account, sub: "2" });
  await runTask(server.deps);
  await store.calendarDisconnect("ana", accountId);
  await store.calendarDisconnect("luis", other.account);
  let failed = false;
  fake.instead = (url) => {
    if (failed || !url.pathname.endsWith("/revoke")) return undefined;
    failed = true;
    return refusal(503, "backendError");
  };
  const lines = await logged(() => runTask(server.deps));
  assertEquals(lines.length, 1);
  assertEquals(store.undos.length, 1);
  assertEquals(fake.revoked.length, 1);
  await runTask(server.deps);
  assertEquals(store.undos, []);
  assertEquals(fake.revoked.length, 2);
  assertEquals(fake.channels.size, 0);
});

Deno.test("an access is taken back even if its channels could not be stopped", async () => {
  // 401 is an access that is lost, which is not a failure here.
  for (
    const [path, status] of [["/token", 503], ["/stop", 503], ["/stop", 401]]
  ) {
    const { server, store, fake, accountId, work } = await begin();
    store.turnOn("ana", work);
    await runTask(server.deps);
    await store.calendarDisconnect("ana", accountId);
    fake.requests.length = 0;
    fake.instead = (url) =>
      url.pathname.endsWith(`${path}`)
        ? refusal(Number(status), "backendError")
        : undefined;
    const lines = await logged(() => runTask(server.deps));
    assertEquals(lines.length, status === 401 ? 0 : 1, `${path} ${status}`);
    assertEquals(fake.revoked.length, 1);
    assertEquals(store.undos, []);
    if (path === "/stop") assertEquals(count(server, "/stop"), 2);
  }
});

Deno.test("a channel that could not be stopped stays for the next time, if nothing is taken back", async () => {
  for (
    const [path, status] of [["/token", 503], ["/stop", 503], ["/stop", 401]]
  ) {
    const { server, store, fake, main } = await begin();
    await runTask(server.deps);
    store.turnOff("ana", main);
    fake.instead = (url) =>
      url.pathname.endsWith(`${path}`)
        ? refusal(Number(status), "backendError")
        : undefined;
    const lines = await logged(() => runTask(server.deps));
    assertEquals(lines.length, 1, `${path} ${status}`);
    assertEquals(store.undos.length, 1);
    assertEquals(fake.revoked, []);

    fake.instead = undefined;
    await runTask(server.deps);
    assertEquals(store.undos, []);
    assertEquals(fake.channels.size, 0);
  }
});

Deno.test("an undo whose access is lost is done, as nothing is left to undo", async () => {
  for (const change of ["off", "disconnected"]) {
    const { server, store, fake, deps, accountId, main } = await begin();
    await runTask(deps);
    const { access } = store.connected[0];
    if (change === "off") store.turnOff("ana", main);
    else await store.calendarDisconnect("ana", accountId);
    await deps.google.revoke(await decrypt(access, deps.key));
    fake.requests.length = 0;
    assertEquals(await logged(() => runTask(deps)), [], change);
    assertEquals(store.undos, []);
    assertEquals(count(server, "/token"), 1);
    assertEquals(count(server, "/stop"), 0);
    assertEquals(count(server, "/revoke"), 0);
  }
});

Deno.test("an undo whose access the key does not open is said, and done", async () => {
  for (const change of ["off", "disconnected", "without channels"]) {
    const { store, fake, deps, accountId, main } = await begin();
    if (change !== "without channels") await runTask(deps);
    if (change === "off") store.turnOff("ana", main);
    else await store.calendarDisconnect("ana", accountId);
    assertEquals(store.undos.length, 1);
    deps.key = btoa("n".repeat(32));
    fake.requests.length = 0;
    const lines = await logged(() => runTask(deps));
    // Turned off, it is still connected, but its list was read today.
    assertEquals(lines.length, 1, change);
    assertEquals(store.undos, []);
    assertEquals(fake.requests, []);
  }
});

Deno.test("a channel that no longer exists is not tried again", async () => {
  const { server, store, fake, main } = await begin();
  await runTask(server.deps);
  fake.channels.clear();
  store.turnOff("ana", main);
  assertEquals(await logged(() => runTask(server.deps)), []);
  assertEquals(store.undos, []);
});

Deno.test("what no longer exists in Google is undone", async () => {
  const { server, store, fake, deps, accountId } = await begin();
  await runTask(deps);
  fake.channels.clear();
  await store.calendarDisconnect("ana", accountId);
  assertEquals(await logged(() => runTask(deps)), []);
  assertEquals(store.undos, []);

  const lost = await connect(server, "ana", server.account);
  await runTask(deps);
  await deps.google.revoke(await decrypt(store.connected[0].access, deps.key));
  await store.calendarDisconnect("ana", lost.account);
  const { length } = fake.revoked;
  assertEquals(await logged(() => runTask(deps)), []);
  assertEquals(store.undos, []);
  assertEquals(fake.revoked.length, length);
});

Deno.test("the channels are stopped before any access is taken back", async () => {
  const { server, store, fake, account, accountId, main, work } = await begin();
  store.turnOn("ana", work);
  await runTask(server.deps);
  assertEquals(fake.channels.size, 2);
  store.turnOff("ana", work);
  await store.calendarDisconnect("ana", accountId);
  // The one that revokes could come first.
  store.undos.reverse();
  await runTask(server.deps);
  assertEquals(fake.channels.size, 0);
  assertEquals(store.undos, []);
  assertEquals(store.watch("ana", main), undefined);
  assertEquals(account.calendars.length, 2);
});

Deno.test("a part of the task that fails does not stop the rest", async () => {
  const { server, store } = await begin();
  store.broken.add("calendarClaim").add("calendarAccountsToList");
  const lines = await logged(() => runTask(server.deps));
  assertEquals(lines.length, 2);
  assertEquals(calls(server, "calendarToUndo"), 1);

  const other = await begin();
  other.store.broken.add("calendarStoreEvents").add("calendarFailed");
  other.store.turnOn("ana", other.work);
  assertEquals((await logged(() => runTask(other.deps))).length, 2);
  assertEquals(calls(other.server, "calendarFailed"), 2);
  assertEquals(calls(other.server, "calendarToUndo"), 1);
});

Deno.test("no log says whose the calendars are, nor what they have", async () => {
  const lines: string[] = [];
  const secrets: string[] = [];
  for (const path of ["/token", "/events", "/watch", "/stop", "/revoke"]) {
    const { server, store, fake, deps, account, accountId, main } =
      await begin();
    account.calendars[0].events = [event("the-id", 1, "Dentist")];
    const { access } = store.connected[0];
    secrets.push(access, await decrypt(access, deps.key), accountId, main);
    if (path === "/stop" || path === "/revoke") {
      await runTask(deps);
      const [channel] = fake.channels.values();
      secrets.push(channel.id, channel.token, channel.resourceId);
      await store.calendarDisconnect("ana", accountId);
    }
    fake.instead = (url) => {
      if (url.pathname.endsWith(path)) {
        throw new Error(`the network, at ${url}, with Dentist`);
      }
      return undefined;
    };
    const written = await logged(() => runTask(server.deps));
    assertEquals(written.length, 1, path);
    lines.push(...written);
  }
  for (
    const secret of [
      ...secrets,
      "ana",
      "Dentist",
      "the-id",
      "client-secret",
      "tick-key",
    ]
  ) assert(!lines.join("\n").includes(secret), secret);
});
