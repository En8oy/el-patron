import { assert, assertEquals, assertNotEquals } from "@std/assert";
import { logged, publicUrl, start } from "./fake_deps.ts";
import { challengeOf, refusal } from "./fake_google.ts";
import { handle } from "./index.ts";
import { accountId, calendarId, decrypt, hash } from "./secrets.ts";

type Server = ReturnType<typeof start>;

const app = "dev.elpatron.app://calendar";
const eventsScope = "https://www.googleapis.com/auth/calendar.events.readonly";
const listScope =
  "https://www.googleapis.com/auth/calendar.calendarlist.readonly";

function post(server: Server, person: string, route: string, body?: unknown) {
  return handle(
    new Request(`${publicUrl}/${route}`, {
      method: "POST",
      headers: { authorization: `Bearer ${person}` },
      body: body === undefined ? undefined : JSON.stringify(body),
    }),
    server.deps,
  );
}

function back(server: Server, query: string) {
  return handle(new Request(`${publicUrl}/return?${query}`), server.deps);
}

/** Goes to Google and accepts. Gives what the app has to give back. */
async function accept(
  server: Server,
  person: string,
  scopes?: string[],
  account = server.account,
) {
  const answer = await post(server, person, "connect", { returnTo: app });
  const { url } = await answer.json();
  const returned = server.fake.accept(url, account, scopes);
  const redirect = await back(server, returned.search.slice(1));
  const { searchParams } = new URL(redirect.headers.get("location")!);
  return {
    state: searchParams.get("state")!,
    code: searchParams.get("code")!,
  };
}

/** Connects, and waits for the reading that goes on after it. */
async function connect(server: Server, person: string) {
  const given = await accept(server, person);
  const answer = await post(server, person, "finish", given);
  assertEquals(answer.status, 200);
  await server.settled();
  return (await answer.json()).accountId as string;
}

async function assertRefused(answer: Response, status: number, error: string) {
  assertEquals(answer.status, status);
  assertEquals(await answer.json(), { error });
}

Deno.test("connecting gives the page of Google, and keeps the state by its hash", async () => {
  const server = start();
  const answer = await post(server, "ana", "connect", { returnTo: app });
  assertEquals(answer.status, 200);
  const { url, state, ...rest } = await answer.json();
  assertEquals(rest, {});
  const page = new URL(url).searchParams;
  assertEquals(page.get("state"), state);
  assertEquals(page.get("redirect_uri"), `${publicUrl}/return`);
  assertEquals([...server.store.logins.keys()], [await hash(state)]);
  const login = server.store.logins.get(await hash(state))!;
  assertEquals(login.user, "ana");
  assertEquals(login.returnTo, app);
  assertEquals(page.get("code_challenge"), await challengeOf(login.verifier));
  assertNotEquals(login.verifier, state);
});

Deno.test("it returns only to the app", async () => {
  const server = start();
  for (
    const returnTo of [
      app,
      "http://localhost:47821/calendar",
      "http://localhost:47822/calendar",
      "http://localhost:47823/calendar",
    ]
  ) {
    const answer = await post(server, "ana", "connect", { returnTo });
    assertEquals(answer.status, 200);
    const { state } = await answer.json();
    const redirect = await back(server, `state=${state}&code=c`);
    assertEquals(redirect.status, 302);
    assertEquals(
      redirect.headers.get("location"),
      `${returnTo}?state=${state}&code=c`,
    );
  }
  const logins = server.store.logins.size;
  for (
    const returnTo of [
      "https://evil.example/calendar",
      "http://localhost:47824/calendar",
      "http://localhost:47821/calendar/",
      "http://localhost:47821/calendar?to=x",
      "http://localhost:47821@evil.example/calendar",
      "https://localhost:47821/calendar",
      "http://127.0.0.1:47821/calendar",
      "dev.elpatron.app://calendar.evil",
      "dev.elpatron.app://sign-in",
      "DEV.ELPATRON.APP://calendar",
    ]
  ) {
    await assertRefused(
      await post(server, "ana", "connect", { returnTo }),
      400,
      "bad_request",
    );
  }
  assertEquals(server.store.logins.size, logins);
});

Deno.test("a return without a known state goes nowhere", async () => {
  const server = start();
  const { state } =
    await (await post(server, "ana", "connect", { returnTo: app })).json();
  for (const query of ["", "code=c", "state=other&code=c", `state=${state}`]) {
    const answer = await back(server, query);
    assertEquals(answer.headers.get("location"), null);
    await assertRefused(answer, 400, "bad_request");
  }
});

Deno.test("a return passes only the state and the code, or a known error", async () => {
  const server = start();
  const { state } =
    await (await post(server, "ana", "connect", { returnTo: app })).json();
  for (
    const [query, passed] of [
      ["code=a%26b%3Dc&scope=x&authuser=0", "code=a%26b%3Dc"],
      ["error=access_denied&error_description=x", "error=access_denied"],
      ["error=access_denied&code=c", "error=access_denied"],
      ["error=%3Cscript%3E", "error=server_error"],
    ]
  ) {
    const answer = await back(server, `state=${state}&${query}`);
    assertEquals(answer.status, 302);
    assertEquals(
      answer.headers.get("location"),
      `${app}?state=${state}&${passed}`,
    );
    assertEquals(answer.headers.get("cache-control"), "no-store");
  }
});

Deno.test("finishing stores the access encrypted, and lists the calendars", async () => {
  const server = start();
  const given = await accept(server, "ana");
  const answer = await post(server, "ana", "finish", given);
  assertEquals(answer.status, 200);
  const id = await accountId("1234");
  assertEquals(await answer.json(), { accountId: id });

  assertEquals(server.store.connected.length, 1);
  const { access, ...rest } = server.store.connected[0];
  assertEquals(rest, {
    user: "ana",
    account: id,
    googleId: "1234",
    email: "ana@example.com",
    lost: false,
    calendars: [
      {
        id: await calendarId(id, "ana@example.com"),
        google_id: "ana@example.com",
        name: "ana@example.com",
        is_primary: 1,
      },
      {
        id: await calendarId(id, "work"),
        google_id: "work",
        name: "Work",
        is_primary: 0,
      },
    ],
  });
  const opened = await decrypt(access, server.deps.key);
  assert(await server.deps.google.accessToken(opened));
  assertEquals(server.fake.revoked, []);
});

Deno.test("what Google calls the email does not matter", async () => {
  const server = start();
  const given = await accept(server, "ana", [
    "openid",
    "https://www.googleapis.com/auth/userinfo.email",
    listScope,
    eventsScope,
  ]);
  const answer = await post(server, "ana", "finish", given);
  assertEquals(answer.status, 200);
  await answer.body?.cancel();
});

Deno.test("the state of a person does not serve another, and is not spent by them", async () => {
  const server = start();
  const given = await accept(server, "ana");
  await assertRefused(
    await post(server, "bob", "finish", given),
    410,
    "expired",
  );
  assertEquals(server.store.connected, []);
  assertEquals((await post(server, "ana", "finish", given)).status, 200);
  assertEquals(server.store.connected.map(({ user }) => user), ["ana"]);
});

Deno.test("a state serves once", async () => {
  const server = start();
  const given = await accept(server, "ana");
  assertEquals((await post(server, "ana", "finish", given)).status, 200);
  await assertRefused(
    await post(server, "ana", "finish", given),
    410,
    "expired",
  );
});

Deno.test("a code that Google does not take has expired", async () => {
  const server = start();
  const { state } = await accept(server, "ana");
  await assertRefused(
    await post(server, "ana", "finish", { state, code: "other" }),
    410,
    "expired",
  );
  assertEquals(server.store.connected, []);
});

Deno.test("without both calendar scopes nothing is stored, and Google takes it back", async () => {
  for (const scopes of [["openid", "email"], [eventsScope], [listScope]]) {
    const server = start();
    const given = await accept(server, "ana", scopes);
    await assertRefused(
      await post(server, "ana", "finish", given),
      409,
      "no_access",
    );
    assertEquals(server.store.connected, []);
    assertEquals(server.fake.revoked.length, 1);
  }
});

Deno.test("taking it back does not break a connection of that Google account", async () => {
  for (const person of ["ana", "bob"]) {
    const server = start();
    await connect(server, "ana");
    const before = structuredClone(server.store.connected);
    const given = await accept(server, person, ["openid", "email"]);
    await assertRefused(
      await post(server, person, "finish", given),
      409,
      "no_access",
    );
    assertEquals(server.fake.revoked, []);
    assertEquals(server.store.connected, before);
  }
});

Deno.test("nothing is taken back if it is not known who uses it", async () => {
  const server = start();
  server.store.broken.add("calendarGoogleInUse");
  const given = await accept(server, "ana", ["openid"]);
  const lines = await logged(async () =>
    await assertRefused(
      await post(server, "ana", "finish", given),
      409,
      "no_access",
    )
  );
  assertEquals(server.fake.revoked, []);
  assertEquals(lines.length, 1);
});

Deno.test("an access that could not be stored is taken back", async () => {
  const server = start();
  server.store.broken.add("calendarConnected");
  const given = await accept(server, "ana");
  await logged(async () =>
    await assertRefused(
      await post(server, "ana", "finish", given),
      500,
      "failed",
    )
  );
  assertEquals(server.fake.revoked.length, 1);
});

Deno.test("the account stays connected if its calendars cannot be listed", async () => {
  for (const status of [500, 401]) {
    const server = start();
    const given = await accept(server, "ana");
    server.fake.instead = (url) =>
      url.pathname.endsWith("/calendarList")
        ? refusal(status, "backendError")
        : undefined;
    const lines = await logged(async () => {
      const answer = await post(server, "ana", "finish", given);
      assertEquals(answer.status, 200);
      assertEquals(await answer.json(), { accountId: await accountId("1234") });
    });
    assertEquals(lines.length, 1);
    const [{ lost, calendars }] = server.store.connected;
    assertEquals({ lost, calendars }, { lost: false, calendars: [] });
    assertEquals(server.fake.revoked, []);
  }
});

Deno.test("finishing answers, and then reads what is due of that person", async () => {
  const server = start();
  const { store, fake, settled } = server;
  await connect(server, "bob");
  const given = await accept(server, "ana");
  for (const watch of store.watches) watch.dueAt = store.now;
  let answered = false;
  let go = () => {};
  const wait = new Promise<void>((resolve) => go = resolve);
  fake.instead = async (url) => {
    if (!url.pathname.endsWith("/events")) return undefined;
    await wait;
    assert(answered);
    return undefined;
  };
  fake.requests.length = 0;
  store.calls.length = 0;
  const answer = await post(server, "ana", "finish", given);
  assertEquals(answer.status, 200);
  answered = true;
  go();
  await settled();
  assertEquals(
    store.watches.filter(({ dueAt }) => dueAt && dueAt > store.now)
      .map(({ user, calendar }) => [user, calendar]),
    [["ana", store.connected[1].calendars[0].id]],
  );
  // What is of everyone is left to the task.
  assertEquals(store.calls.includes("calendarAccountsToList"), false);
  assertEquals(store.calls.includes("calendarToUndo"), false);
});

Deno.test("an access that could not be encrypted is taken back", async () => {
  const server = start();
  const given = await accept(server, "ana");
  server.deps.key = btoa("short");
  await logged(async () =>
    await assertRefused(
      await post(server, "ana", "finish", given),
      500,
      "failed",
    )
  );
  assertEquals(server.fake.revoked.length, 1);
  assertEquals(server.store.connected, []);
});

Deno.test("connecting again replaces the access", async () => {
  const server = start();
  await connect(server, "ana");
  const before = server.store.connected[0].access;
  await connect(server, "ana");
  assertEquals(server.store.connected.length, 1);
  assertNotEquals(server.store.connected[0].access, before);
  assertEquals(server.fake.revoked, []);
});

Deno.test("disconnecting takes only the account of that person", async () => {
  const server = start();
  const id = await connect(server, "ana");
  await connect(server, "bob");
  for (
    const [person, accountId, left] of [
      ["eva", id, ["ana", "bob"]],
      ["ana", "f".repeat(32), ["ana", "bob"]],
      ["ana", id, ["bob"]],
      ["ana", id, ["bob"]],
    ] as [string, string, string[]][]
  ) {
    const answer = await post(server, person, "disconnect", { accountId });
    assertEquals(answer.status, 204);
    assertEquals(server.store.connected.map(({ user }) => user), left);
  }
  // Whether to take it back from Google is decided by the task.
  assertEquals(server.fake.revoked, []);
});

Deno.test("listing brings the calendars of every account of the person, and of nobody else", async () => {
  const server = start();
  const { account, store } = server;
  await connect(server, "ana");
  await connect(server, "bob");
  const other = { ...account, sub: "5678", calendars: [account.calendars[1]] };
  const given = await accept(server, "ana", undefined, other);
  assertEquals((await post(server, "ana", "finish", given)).status, 200);

  account.calendars.push({ id: "new", events: [] });
  other.calendars = [];
  assertEquals((await post(server, "ana", "list")).status, 204);
  assertEquals(
    store.connected.map(({ user, googleId, calendars }) => [
      user,
      googleId,
      calendars.length,
    ]),
    [["ana", "1234", 3], ["bob", "1234", 2], ["ana", "5678", 0]],
  );
});

Deno.test("an access that is lost is marked, and the others go on", async () => {
  const server = start();
  const { account, store, deps } = server;
  await connect(server, "ana");
  const other = { ...account, sub: "5678" };
  const given = await accept(server, "ana", undefined, other);
  await post(server, "ana", "finish", given);
  await server.settled();
  await deps.google.revoke(await decrypt(store.connected[0].access, deps.key));
  other.calendars = [];

  assertEquals((await post(server, "ana", "list")).status, 204);
  assertEquals(
    store.connected.map(({ lost, calendars }) => [lost, calendars.length]),
    [[true, 2], [false, 0]],
  );
});

Deno.test("an access that the key does not open is lost", async () => {
  const server = start();
  const { store, fake, deps } = server;
  await connect(server, "ana");
  deps.key = btoa("n".repeat(32));
  fake.requests.length = 0;
  const lines = await logged(async () =>
    assertEquals((await post(server, "ana", "list")).status, 204)
  );
  assertEquals(lines.length, 1);
  assertEquals(store.connected.map(({ lost }) => lost), [true]);
  assertEquals(fake.requests, []);

  await connect(server, "ana");
  assertEquals(store.connected.map(({ lost }) => lost), [false]);
});

Deno.test("a list that fails is said, and the others go on", async () => {
  const server = start();
  const { account, store, fake } = server;
  await connect(server, "ana");
  const other = { ...account, sub: "5678" };
  const given = await accept(server, "ana", undefined, other);
  await post(server, "ana", "finish", given);
  await server.settled();
  account.calendars = other.calendars = [];
  let asked = 0;
  fake.instead = (url) =>
    url.pathname.endsWith("/calendarList") && asked++ === 0
      ? refusal(500, "backendError")
      : undefined;

  const lines = await logged(async () =>
    await assertRefused(await post(server, "ana", "list"), 500, "failed")
  );
  assertEquals(lines.length, 1);
  assertEquals(store.connected.map(({ lost }) => lost), [false, false]);
  assertEquals(
    store.connected.map(({ calendars }) => calendars.length).sort(),
    [0, 2],
  );
});

Deno.test("no answer and no log has a secret", async () => {
  const server = start();
  const { store, deps, fake } = server;
  const secrets = [deps.key, deps.tickKey, fake.clientSecret, "ana@example"];
  const answers: string[] = [];
  const keep = async (answer: Response) => {
    answers.push(Deno.inspect([...answer.headers]) + await answer.text());
  };
  const lines = await logged(async () => {
    const connecting = await post(server, "ana", "connect", { returnTo: app });
    await keep(connecting.clone());
    const { url } = await connecting.json();
    secrets.push([...store.logins.values()][0].verifier);
    const returned = fake.accept(url, server.account);
    await keep(await back(server, returned.search.slice(1)));
    const given = Object.fromEntries(returned.searchParams);
    await keep(await post(server, "ana", "finish", given));
    await keep(await post(server, "ana", "finish", given));
    const { access } = store.connected[0];
    secrets.push(access, await decrypt(access, deps.key));

    // And when things fail.
    for (
      const broken of [
        "calendarConnected",
        "calendarStoreList",
        "calendarGoogleInUse",
      ] as const
    ) {
      store.broken.add(broken);
      const again = await accept(server, "ana");
      await keep(await post(server, "ana", "finish", again));
      secrets.push(again.code);
    }
    await keep(await post(server, "ana", "list"));
    fake.instead = () => refusal(500, "backendError");
    await keep(await post(server, "ana", "list"));
    const last = await accept(server, "ana");
    await keep(await post(server, "ana", "finish", last));
    secrets.push(last.code);
    await server.settled();
  });
  assertEquals(lines.length > 3, true);
  for (const text of [...answers, ...lines]) {
    for (const secret of secrets) {
      assert(!text.includes(secret), `${secret} is in ${text}`);
    }
  }
});
