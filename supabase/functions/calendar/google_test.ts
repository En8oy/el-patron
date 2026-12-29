import {
  assert,
  assertEquals,
  assertNotInstanceOf,
  assertRejects,
} from "@std/assert";
import {
  challengeOf,
  type FakeAccount,
  type FakeCalendar,
  FakeGoogle,
  refusal,
} from "./fake_google.ts";
import { AccessLost, Google, NoPush } from "./google.ts";

const redirectUri = "http://localhost:54321/functions/v1/calendar/return";
const verifier = "verifier-of-the-test";
const calendarScopes = [
  "https://www.googleapis.com/auth/calendar.events.readonly",
  "https://www.googleapis.com/auth/calendar.calendarlist.readonly",
];
const from = new Date("2026-12-27T00:00:00Z");
const to = new Date("2027-01-28T00:00:00Z");

/** A false Google with one person, and the client that talks to it. */
function start(calendar: Partial<FakeCalendar> = {}) {
  const fake = new FakeGoogle();
  const main: FakeCalendar = {
    id: "ana@example.com",
    primary: true,
    events: [],
    ...calendar,
  };
  const account: FakeAccount = {
    sub: "1234",
    email: "ana@example.com",
    calendars: [main],
  };
  const { clientId, clientSecret } = fake;
  const google = new Google({ clientId, clientSecret, fetch: fake.fetch });
  return { fake, account, main, google };
}

async function connect(
  { fake, account, google }: ReturnType<typeof start>,
  scopes?: string[],
) {
  const page = google.pageUrl({
    state: "state",
    challenge: await challengeOf(verifier),
    redirectUri,
  });
  const code = fake.accept(page, account, scopes).searchParams.get("code")!;
  const connected = await google.exchange(code, verifier, redirectUri);
  return {
    ...connected,
    code,
    token: await google.accessToken(connected.refreshToken),
  };
}

/** What is stored of events that Google gives. */
async function stored(...events: Record<string, unknown>[]) {
  const all = start({ events });
  const { token } = await connect(all);
  return await all.google.events(token, all.main.id, "cal", from, to);
}

const hours = {
  start: { dateTime: "2026-12-30T10:00:00-06:00" },
  end: { dateTime: "2026-12-30T11:30:00-06:00" },
};

Deno.test("the page asks for the four scopes, without the client's secret", () => {
  const { google, fake } = start();
  const page = new URL(
    google.pageUrl({
      state: "the state",
      challenge: "the challenge",
      redirectUri,
    }),
  );
  assertEquals(
    page.origin + page.pathname,
    "https://accounts.google.com/o/oauth2/v2/auth",
  );
  assertEquals(Object.fromEntries(page.searchParams), {
    client_id: fake.clientId,
    redirect_uri: redirectUri,
    response_type: "code",
    scope: ["openid", "email", ...calendarScopes].join(" "),
    access_type: "offline",
    prompt: "consent select_account",
    state: "the state",
    code_challenge: "the challenge",
    code_challenge_method: "S256",
  });
});

Deno.test("a code gives who the person is, the access and what they granted", async () => {
  const all = start();
  all.account.email = "añá@example.com";
  const connected = await connect(all, ["openid", "email", calendarScopes[0]]);
  assertEquals(connected.sub, "1234");
  assertEquals(connected.email, "añá@example.com");
  assertEquals(connected.scopes, ["openid", "email", calendarScopes[0]]);
  assert(connected.refreshToken.startsWith("1//"));
});

Deno.test("a used code, or a wrong verifier, is an access that is lost", async () => {
  const all = start();
  const { code } = await connect(all);
  await assertRejects(
    () => all.google.exchange(code, verifier, redirectUri),
    AccessLost,
  );
  const page = all.google.pageUrl({
    state: "s",
    challenge: await challengeOf("other"),
    redirectUri,
  });
  const other = all.fake.accept(page, all.account).searchParams.get("code")!;
  await assertRejects(
    () => all.google.exchange(other, verifier, redirectUri),
    AccessLost,
  );
});

Deno.test("an answer without the lasting access is an error", async () => {
  const { fake, google } = start();
  fake.instead = () =>
    Response.json({
      access_token: "a",
      scope: "openid",
      id_token: "e30.e30.x",
    });
  await assertRejects(
    () => google.exchange("code", verifier, redirectUri),
    Error,
    "exchange",
  );
});

Deno.test("every calendar is listed, with the name that the person gave it", async () => {
  const all = start({ summary: "ana@example.com", summaryOverride: "Mine" });
  all.account.calendars.push(
    {
      id: "work",
      summary: "W".repeat(1500),
      accessRole: "freeBusyReader",
      events: [],
    },
    { id: "bare", events: [] },
    { id: "work", summary: "Work again", events: [] },
  );
  all.fake.pageSize = 1;
  const { token } = await connect(all);
  assertEquals(await all.google.calendars(token), [
    { googleId: "ana@example.com", name: "Mine", isPrimary: true },
    { googleId: "work", name: "Work again", isPrimary: false },
    { googleId: "bare", name: "bare", isPrimary: false },
  ]);
  const asked = all.fake.requests.filter(({ url }) =>
    url.pathname.endsWith("/calendarList")
  );
  assertEquals(asked.map(({ url }) => url.searchParams.get("maxResults")), [
    "250",
    "250",
    "250",
    "250",
  ]);
});

Deno.test("the events are asked date by date, in the window, through every page", async () => {
  const all = start({
    id: "a#b/c@example.com",
    events: [1, 2, 3, 4, 5].map((id) => ({ id: `e${id}`, ...hours })),
  });
  all.fake.pageSize = 2;
  const { token } = await connect(all);
  const events = await all.google.events(token, all.main.id, "cal", from, to);
  assertEquals(events.map(({ id }) => id), [
    "cal:e1",
    "cal:e2",
    "cal:e3",
    "cal:e4",
    "cal:e5",
  ]);
  const asked = all.fake.requests.filter(({ url }) =>
    url.pathname.endsWith("/events")
  );
  assertEquals(asked.map(({ url }) => url.searchParams.get("pageToken")), [
    null,
    "2",
    "4",
  ]);
  for (const { url } of asked) {
    assertEquals(url.searchParams.get("singleEvents"), "true");
    assertEquals(url.searchParams.get("maxResults"), "2500");
    assertEquals(url.searchParams.get("timeMin"), "2026-12-27T00:00:00.000Z");
    assertEquals(url.searchParams.get("timeMax"), "2027-01-28T00:00:00.000Z");
  }
});

Deno.test("only what is used is asked, and of the guests only the person", async () => {
  const guests = [1, 2, 3].map((id) => ({
    email: `guest${id}@example.com`,
    responseStatus: "declined",
  }));
  const event = {
    ...hours,
    description: "The description",
    htmlLink: "https://calendar.example/event",
    hangoutLink: "https://meet.example/abc",
    organizer: guests[0],
  };
  const me = { email: "ana@example.com", self: true };
  const all = start({
    summary: "Mine",
    accessRole: "owner",
    events: [
      {
        id: "s_1",
        recurringEventId: "s",
        summary: "Meeting",
        location: "Room 2",
        ...event,
        attendees: [...guests, { ...me, responseStatus: "accepted" }],
      },
      {
        id: "declined",
        ...event,
        attendees: [...guests, { ...me, responseStatus: "declined" }],
      },
      { id: "of others", ...event, attendees: guests },
    ],
  });
  all.fake.pageSize = 2;
  const { token } = await connect(all);
  const answers: string[] = [];
  const google = new Google({
    clientId: all.fake.clientId,
    clientSecret: all.fake.clientSecret,
    fetch: async (input, init) => {
      const answer = await all.fake.fetch(input, init);
      answers.push(await answer.clone().text());
      return answer;
    },
  });
  const events = await google.events(token, all.main.id, "cal", from, to);
  assertEquals(
    events.map(({ id, series_id, name, place }) => [
      id,
      series_id,
      name,
      place,
    ]),
    [["cal:s_1", "s", "Meeting", "Room 2"], [
      "cal:of others",
      null,
      null,
      null,
    ]],
  );
  assertEquals((await google.calendars(token)).map(({ name }) => name), [
    "Mine",
  ]);
  assertEquals(answers.length, 3);
  const given = answers.join("\n");
  for (
    const other of [
      "guest",
      "description",
      "https://",
      "organizer",
      "accessRole",
    ]
  ) assert(!given.includes(other), other);
});

Deno.test("a list that is empty can come without its items", async () => {
  const all = start();
  const { token } = await connect(all);
  const events = () => all.google.events(token, all.main.id, "cal", from, to);
  assertEquals(await events(), []);
  all.fake.instead = () => Response.json({ kind: "calendar#events" });
  assertEquals(await events(), []);
});

Deno.test("a page that fails, or is not a list, gives no partial list", async () => {
  const all = start({
    events: [1, 2, 3].map((id) => ({ id: `e${id}`, ...hours })),
  });
  all.fake.pageSize = 2;
  const { token } = await connect(all);
  const second = (answer: () => Response) => (url: URL) =>
    url.searchParams.has("pageToken") ? answer() : undefined;
  for (
    const answer of [
      () => refusal(503, "backendError"),
      () => Response.json({}),
      () => new Response("<html>"),
      () => new Response("null"),
    ]
  ) {
    all.fake.instead = second(answer);
    await assertRejects(
      () => all.google.events(token, all.main.id, "cal", from, to),
      Error,
      "events",
    );
  }
});

Deno.test("an event that comes in two pages is given once, as it was last", async () => {
  const events = await stored(
    { id: "e", summary: "Before", ...hours },
    { id: "e", summary: "After", ...hours },
  );
  assertEquals(events.map(({ name }) => name), ["After"]);
});

Deno.test("an event with hours keeps its instant, its name, place and series", async () => {
  assertEquals(
    await stored(
      {
        id: "s_1",
        recurringEventId: "s",
        summary: "Meeting",
        location: "Room 2",
        ...hours,
      },
      {
        id: "e",
        start: { dateTime: "2026-12-30T10:00:00+05:30" },
        end: { dateTime: "2026-12-30T05:00:00Z" },
      },
    ),
    [
      {
        id: "cal:s_1",
        series_id: "s",
        name: "Meeting",
        place: "Room 2",
        all_day: 0,
        starts_at: "2026-12-30T16:00:00.000Z",
        ends_at: "2026-12-30T17:30:00.000Z",
        first_day: null,
        last_day: null,
      },
      {
        id: "cal:e",
        series_id: null,
        name: null,
        place: null,
        all_day: 0,
        starts_at: "2026-12-30T04:30:00.000Z",
        ends_at: "2026-12-30T05:00:00.000Z",
        first_day: null,
        last_day: null,
      },
    ],
  );
});

Deno.test("an event of all day has both days included", async () => {
  const day = (id: string, first: string, end?: string) => ({
    id,
    start: { date: first },
    end: { date: end },
  });
  const events = await stored(
    day("one", "2026-12-30", "2026-12-31"),
    day("year", "2026-12-30", "2027-01-02"),
    day("same", "2026-12-30", "2026-12-30"),
    day("back", "2026-12-30", "2026-12-01"),
    day("none", "2026-12-30"),
    day("wrong", "2026-12-30", "tomorrow"),
    day("month", "2027-01-31", "2027-02-01"),
    day("leap", "2028-02-28", "2028-03-01"),
  );
  assertEquals(events.map((e) => [e.id, e.first_day, e.last_day]), [
    ["cal:one", "2026-12-30", "2026-12-30"],
    ["cal:year", "2026-12-30", "2027-01-01"],
    ["cal:same", "2026-12-30", "2026-12-30"],
    ["cal:back", "2026-12-30", "2026-12-30"],
    ["cal:none", "2026-12-30", "2026-12-30"],
    ["cal:wrong", "2026-12-30", "2026-12-30"],
    ["cal:month", "2027-01-31", "2027-01-31"],
    ["cal:leap", "2028-02-28", "2028-02-29"],
  ]);
  for (const e of events) {
    assertEquals([e.all_day, e.starts_at, e.ends_at], [1, null, null]);
  }
});

Deno.test("an event without a usable end has no duration", async () => {
  const start = hours.start;
  const events = await stored(
    { id: "unspecified", endTimeUnspecified: true, ...hours },
    { id: "none", start },
    { id: "back", start, end: { dateTime: "2026-12-30T09:00:00-06:00" } },
    { id: "wrong", start, end: { dateTime: "later" } },
    { id: "far", start, end: { dateTime: "9999-12-31T23:00:00-05:00" } },
  );
  assertEquals(
    events.map((e) => [e.starts_at, e.ends_at]),
    Array(5).fill(["2026-12-30T16:00:00.000Z", null]),
  );
});

Deno.test("an event without a usable start is left out, and the others stay", async () => {
  const events = await stored(
    { id: "none", end: hours.end },
    { id: "empty", start: {}, end: {} },
    { id: "hour", start: { dateTime: "soon" }, end: hours.end },
    {
      id: "no zone",
      start: { dateTime: "2026-12-30T10:00:00" },
      end: hours.end,
    },
    { id: "day", start: { date: "30/12/2026" }, end: { date: "2026-12-31" } },
    {
      id: "february",
      start: { date: "2027-02-30" },
      end: { date: "2027-03-02" },
    },
    // In UTC, the years 0 and 10000, which the database does not take.
    {
      id: "old",
      start: { dateTime: "0001-01-01T00:00:00+05:00" },
      end: hours.end,
    },
    { id: "far", start: { dateTime: "9999-12-31T23:00:00-05:00" } },
    { id: "good", ...hours },
  );
  assertEquals(events.map(({ id }) => id), ["cal:good"]);
});

Deno.test("names and places are cut to what the database takes", async () => {
  const [long, empty] = await stored(
    {
      id: "long",
      summary: "😀".repeat(1200),
      location: "p\u0000\ud800" + "x".repeat(1200),
      ...hours,
    },
    { id: "empty", summary: "", ...hours },
  );
  assertEquals(long.name, "😀".repeat(1000));
  assertEquals(long.place, "p\ufffd" + "x".repeat(998));
  assertEquals(empty.name, null);
});

Deno.test("a list with an item without an id is an incomplete answer", async () => {
  const all = start();
  const { token } = await connect(all);
  for (const item of [{ ...hours }, { id: 7, ...hours }, null]) {
    all.fake.instead = () =>
      Response.json({ items: [{ id: "good", ...hours }, item] });
    await assertRejects(
      () => all.google.events(token, all.main.id, "cal", from, to),
      Error,
      "incomplete answer to events",
    );
    await assertRejects(
      () => all.google.calendars(token),
      Error,
      "incomplete answer to calendars",
    );
  }
});

Deno.test("a name or a place that is not a text is none", async () => {
  const [event] = await stored({
    id: "e",
    summary: 7,
    location: { room: 2 },
    ...hours,
  });
  assertEquals([event.name, event.place], [null, null]);

  const all = start();
  const { token } = await connect(all);
  all.fake.instead = () =>
    Response.json({
      items: [{ id: "c", summaryOverride: 7, summary: "Work" }],
    });
  assertEquals((await all.google.calendars(token))[0].name, "Work");
});

Deno.test("what the person does not attend is left out", async () => {
  const answered = (id: string, responseStatus: string) => ({
    id,
    attendees: [{ responseStatus: "declined" }, { self: true, responseStatus }],
    ...hours,
  });
  const events = await stored(
    { id: "cancelled", status: "cancelled", ...hours },
    { id: "place", eventType: "workingLocation", ...hours },
    answered("declined", "declined"),
    answered("needsAction", "needsAction"),
    answered("tentative", "tentative"),
    answered("accepted", "accepted"),
  );
  assertEquals(events.map(({ id }) => id), [
    "cal:needsAction",
    "cal:tentative",
    "cal:accepted",
  ]);
});

Deno.test("an access that Google took back is lost", async () => {
  const all = start();
  const { refreshToken, token } = await connect(all);
  await all.google.revoke(refreshToken);
  assertEquals(all.fake.revoked, [refreshToken]);
  await assertRejects(() => all.google.accessToken(refreshToken), AccessLost);
  await assertRejects(() => all.google.calendars(token), AccessLost);
});

Deno.test("a client that Google does not know is not an access that is lost", async () => {
  const { fake } = start();
  const google = new Google({
    clientId: fake.clientId,
    clientSecret: "wrong",
    fetch: fake.fetch,
  });
  assertNotInstanceOf(
    await assertRejects(() => google.accessToken("1//any"), Error),
    AccessLost,
  );
});

Deno.test("a limit or a failure of Google is an ordinary error", async () => {
  const all = start();
  const { token, refreshToken } = await connect(all);
  for (
    const [status, reason] of [[403, "rateLimitExceeded"], [
      429,
      "rateLimitExceeded",
    ], [500, "backendError"]] as const
  ) {
    all.fake.instead = () => refusal(status, reason);
    for (
      const ask of [
        () => all.google.calendars(token),
        () => all.google.accessToken(refreshToken),
      ]
    ) {
      const error = await assertRejects(ask, Error, `${status} ${reason}`);
      assertNotInstanceOf(error, AccessLost);
      assertNotInstanceOf(error, NoPush);
    }
  }
});

Deno.test("a channel is opened with its token, and stopped", async () => {
  const all = start();
  const { token } = await connect(all);
  const channel = {
    id: "channel",
    token: "secret",
    address: "https://example.com/notice",
  };
  const { resourceId, expiresAt } = await all.google.watch(
    token,
    all.main.id,
    channel,
  );
  const opened = all.fake.channels.get("channel")!;
  assertEquals([opened.token, opened.address, opened.calendar], [
    channel.token,
    channel.address,
    all.main.id,
  ]);
  assertEquals([resourceId, expiresAt.getTime()], [
    opened.resourceId,
    opened.expiration,
  ]);
  await all.google.stop(token, "channel", resourceId);
  assertEquals(all.fake.channels.size, 0);
});

Deno.test("a channel without its data is an error", async () => {
  const all = start();
  const { token } = await connect(all);
  const channel = {
    id: "channel",
    token: "secret",
    address: "https://example.com/notice",
  };
  for (
    const answer of [{ resourceId: "r" }, {
      resourceId: "r",
      expiration: "soon",
    }, { expiration: 1 }]
  ) {
    all.fake.instead = () => Response.json(answer);
    await assertRejects(
      () => all.google.watch(token, all.main.id, channel),
      Error,
      "watch",
    );
  }
});

Deno.test("a calendar that does not admit notices says so, whatever the status", async () => {
  const all = start({ noPush: true });
  const { token } = await connect(all);
  const watch = () =>
    all.google.watch(token, all.main.id, {
      id: "c",
      token: "t",
      address: "https://example.com",
    });
  await assertRejects(watch, NoPush);
  all.fake.instead = () => refusal(403, "pushNotSupportedForRequestedResource");
  await assertRejects(watch, NoPush);
});

Deno.test("stopping or revoking what no longer exists succeeds, but not a failure", async () => {
  const all = start();
  const { token } = await connect(all);
  await all.google.stop(token, "unknown", "resource");
  await all.google.revoke("1//unknown");
  all.fake.instead = () => refusal(500, "backendError");
  await assertRejects(() => all.google.stop(token, "unknown", "resource"));
  await assertRejects(() => all.google.revoke("1//unknown"));
  all.fake.instead = () =>
    Response.json({ error: "invalid_request" }, { status: 400 });
  await assertRejects(() => all.google.revoke("1//unknown"));
});

Deno.test("no error tells what was sent or received", async () => {
  const failures: (typeof fetch)[] = [
    (url) =>
      Promise.reject(
        new TypeError(`error sending request for url (${url}): SECRET`),
      ),
    () => Promise.resolve(new Response("SECRET, not JSON")),
    () => Promise.resolve(new Response("SECRET, not JSON", { status: 500 })),
    () =>
      Promise.resolve(
        Response.json({ error: "SECRET 1", error_description: "SECRET" }, {
          status: 400,
        }),
      ),
    () =>
      Promise.resolve(
        Response.json({
          error: { message: "SECRET", errors: [{ reason: "a SECRET" }] },
        }, { status: 401 }),
      ),
  ];
  for (const fetch of failures) {
    const google = new Google({
      clientId: "id",
      clientSecret: "SECRET",
      fetch,
    });
    for (
      const ask of [
        () => google.exchange("SECRET", "SECRET", redirectUri),
        () => google.accessToken("SECRET"),
        () => google.events("SECRET", "ana@example.com", "cal", from, to),
        () =>
          google.watch("SECRET", "ana@example.com", {
            id: "c",
            token: "SECRET",
            address: "https://example.com",
          }),
      ]
    ) {
      const error = await assertRejects(ask, Error);
      const told = Deno.inspect(error);
      assert(
        !told.includes("SECRET") && !told.includes("ana@") &&
          !told.includes("ana%40"),
        told,
      );
    }
  }
});

Deno.test("a request that takes 20 seconds is given up", async () => {
  const timeout = AbortSignal.timeout;
  const limits: number[] = [];
  AbortSignal.timeout = (limit) => {
    limits.push(limit);
    return AbortSignal.abort(new DOMException("late", "TimeoutError"));
  };
  try {
    // The one of the platform: with its signal aborted, it does not reach the network.
    const google = new Google({
      clientId: "id",
      clientSecret: "secret",
      fetch,
    });
    await assertRejects(
      () => google.accessToken("1//any"),
      Error,
      "TimeoutError",
    );
    assertEquals(limits, [20_000]);
  } finally {
    AbortSignal.timeout = timeout;
  }
});

Deno.test("the hosts can be others", async () => {
  const { fake } = start();
  const hosts = {
    accounts: "http://fake:1",
    token: "http://fake:2",
    api: "http://fake:3",
  };
  const google = new Google({
    clientId: fake.clientId,
    clientSecret: fake.clientSecret,
    fetch: fake.fetch,
    hosts,
  });
  const page = google.pageUrl({ state: "s", challenge: "c", redirectUri });
  assertEquals(new URL(page).origin, hosts.accounts);
  await assertRejects(() => google.accessToken("1//any"));
  await assertRejects(() => google.calendars("any"));
  await google.revoke("1//any");
  assertEquals(fake.requests.map(({ url }) => url.origin), [
    hosts.token,
    hosts.api,
    hosts.token,
  ]);
});
