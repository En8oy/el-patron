import { assert, assertEquals, assertRejects, assertThrows } from "@std/assert";
import { createClient } from "@supabase/supabase-js";
import { logged, publicUrl, start } from "./fake_deps.ts";
import {
  accessKey,
  googleHosts,
  handle,
  personOf,
  publicUrl as urlFrom,
  secretKey,
} from "./index.ts";

const app = "dev.elpatron.app://calendar";

function request(method: string, route: string, body?: BodyInit) {
  return new Request(`${publicUrl}/${route}`, {
    method,
    headers: { authorization: "Bearer ana" },
    body,
  });
}

Deno.test("without a session, nothing is done", async () => {
  const { deps, store, fake } = start();
  store.logins.set("h", { user: "ana", verifier: "v", returnTo: app });
  for (const route of ["connect", "finish", "disconnect", "list"]) {
    const answer = await handle(
      new Request(`${publicUrl}/${route}`, { method: "POST", body: "{" }),
      deps,
    );
    assertEquals(answer.status, 401, route);
    assertEquals(await answer.json(), { error: "no_session" });
  }
  assertEquals(store.logins.size, 1);
  assertEquals(fake.requests, []);
});

Deno.test("what is not a route is not found", async () => {
  const { deps } = start();
  for (
    const [method, route] of [
      ["GET", "connect"],
      ["GET", "finish"],
      ["POST", "return"],
      ["POST", ""],
      ["POST", "other"],
      ["POST", "connect/x"],
      ["POST", "x/connect"],
    ]
  ) {
    const answer = await handle(request(method, route), deps);
    assertEquals(answer.status, 404, `${method} ${route}`);
    assertEquals(await answer.json(), { error: "not_found" });
  }
});

Deno.test("the runtime gives the address without what is before the name", async () => {
  const { deps } = start();
  const answer = await handle(
    new Request("http://localhost/calendar/list", {
      method: "POST",
      headers: { authorization: "Bearer ana" },
    }),
    deps,
  );
  assertEquals(answer.status, 204);
});

Deno.test("a body that is not the expected one is refused", async () => {
  const { deps, store } = start();
  for (
    const [route, body] of [
      ["connect", undefined],
      ["connect", ""],
      ["connect", "{"],
      ["connect", "null"],
      ["connect", "[]"],
      ["connect", `"${app}"`],
      ["connect", "{}"],
      ["connect", `{"returnTo":["${app}"]}`],
      ["finish", `{"state":"s"}`],
      ["finish", `{"state":"s","code":1}`],
      ["finish", `{"state":"","code":"c"}`],
      ["disconnect", `{"accountId":null}`],
      // Postgres does not take it in a text.
      ["disconnect", `{"accountId":"\\u0000"}`],
    ] as [string, string | undefined][]
  ) {
    const answer = await handle(request("POST", route, body), deps);
    assertEquals(answer.status, 400, `${route} ${body}`);
    assertEquals(await answer.json(), { error: "bad_request" });
  }
  assertEquals(store.logins.size, 0);
});

Deno.test("a body of more than 10 kB is refused without reading it whole", async () => {
  const { deps } = start();
  const good = JSON.stringify({ returnTo: app });
  const fits = good + " ".repeat(10_000 - good.length);
  assertEquals(
    (await handle(request("POST", "connect", fits), deps)).status,
    200,
  );
  assertEquals(
    (await handle(request("POST", "connect", `${fits} `), deps)).status,
    400,
  );

  let sent = 0;
  const endless = new ReadableStream<Uint8Array>({
    pull(controller) {
      sent += 1000;
      controller.enqueue(new Uint8Array(1000).fill(32));
    },
  });
  assertEquals(
    (await handle(request("POST", "connect", endless), deps)).status,
    400,
  );
  assertEquals(sent < 20_000, true);
});

Deno.test("a failure says nothing of itself, and only its name is logged", async () => {
  const { deps } = start();
  deps.person = () => Promise.reject(new TypeError("the secret"));
  const lines = await logged(async () => {
    const answer = await handle(request("POST", "list"), deps);
    assertEquals(answer.status, 500);
    assertEquals(await answer.json(), { error: "failed" });
  });
  assertEquals(lines.length, 1);
  assertEquals(lines[0].includes("TypeError"), true);
  assertEquals(lines[0].includes("the secret"), false);
});

Deno.test("the person is who Auth says", async () => {
  let answer = () => Response.json({ id: "a-person" });
  const asked: Request[] = [];
  const person = personOf(createClient("http://auth.example", "the-key", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: (input, init) => {
        asked.push(new Request(input, init));
        return Promise.resolve(answer());
      },
    },
  }));
  const withToken = (authorization?: string) =>
    person(
      new Request(publicUrl, {
        headers: authorization ? { authorization } : {},
      }),
    );

  assertEquals(await withToken("Bearer the-token"), "a-person");
  assertEquals(asked[0].url, "http://auth.example/auth/v1/user");
  assertEquals(asked[0].headers.get("authorization"), "Bearer the-token");
  assertEquals(await withToken(), null);
  assertEquals(await withToken("Basic abc"), null);
  // A key of the project, which Auth would not take for a session.
  assertEquals(await withToken("Bearer sb_publishable_abc"), null);
  assertEquals(await withToken("Bearer sb_secret_abc"), null);
  assertEquals(asked.length, 1);

  for (const code of ["bad_jwt", "user_not_found", "session_not_found"]) {
    answer = () => Response.json({ code, message: code }, { status: 403 });
    assertEquals(await withToken("Bearer old"), null, code);
  }
  // That Auth fails, or does not take the key, is not that there is no session.
  for (const status of [401, 429, 500]) {
    answer = () => Response.json({ message: "no" }, { status });
    await assertRejects(() => withToken("Bearer the-token"));
  }
});

Deno.test("the new secret key goes before the old one", () => {
  const SUPABASE_SECRET_KEYS = `{"default":"new","other":"x"}`;
  const SUPABASE_SERVICE_ROLE_KEY = "old";
  const from = (env: Record<string, string>) =>
    secretKey({ get: (name) => env[name] });
  assertEquals(
    from({ SUPABASE_SECRET_KEYS, SUPABASE_SERVICE_ROLE_KEY }),
    "new",
  );
  assertEquals(from({ SUPABASE_SECRET_KEYS }), "new");
  assertEquals(from({ SUPABASE_SERVICE_ROLE_KEY }), "old");
  assertEquals(
    from({ SUPABASE_SECRET_KEYS: "{}", SUPABASE_SERVICE_ROLE_KEY }),
    "old",
  );
});

Deno.test("secret keys that are not JSON are an error that does not show them", () => {
  for (const wrong of ["sb_secret_abc", `{"default":"sb_secret_abc"`]) {
    const error = assertThrows(
      () =>
        secretKey({
          get: (name) => name === "SUPABASE_SECRET_KEYS" ? wrong : "old",
        }),
      Error,
    );
    assertEquals(error.message, "SUPABASE_SECRET_KEYS is not JSON");
    assert(!Deno.inspect(error).includes("sb_secret_abc"));
  }
});

Deno.test("the key of the access has to be of 32 bytes in base64", () => {
  const from = (value?: string) => accessKey({ get: () => value });
  const good = btoa("k".repeat(32));
  assertEquals(from(good), good);
  for (
    const wrong of [
      btoa("k".repeat(31)),
      btoa("k".repeat(33)),
      "k".repeat(32),
      "not base64!",
    ]
  ) {
    const error = assertThrows(() => from(wrong), Error);
    assertEquals(
      error.message,
      "CALENDAR_ACCESS_KEY is not 32 bytes in base64",
    );
    assert(!Deno.inspect(error).includes(wrong));
  }
  assertThrows(() => from(), Error, "CALENDAR_ACCESS_KEY is missing");
});

Deno.test("the hosts of Google are others only if they are given", () => {
  const from = (value?: string) =>
    googleHosts({
      get: (name) => name === "GOOGLE_HOSTS" ? value : "http://kong:8000",
    });
  assertEquals(from(), undefined);
  assertEquals(from(""), undefined);
  const hosts = {
    accounts: "http://a.test",
    token: "http://t.test",
    api: "http://api.test",
  };
  assertEquals(from(JSON.stringify(hosts)), hosts);
  for (const wrong of ["{", "null", `{"accounts":"http://a.test"}`]) {
    assertThrows(() => from(wrong), Error, "GOOGLE_HOSTS is not");
  }
});

Deno.test("the function is where its server is, or where a local one says", () => {
  const from = (env: Record<string, string>) =>
    urlFrom({ get: (name) => env[name] });
  const route = "/functions/v1/calendar";
  const local = `http://127.0.0.1:54321${route}`;
  const hosted = "https://a-project.example";
  assertEquals(from({ SUPABASE_URL: hosted }), hosted + route);
  assertEquals(
    from({ SUPABASE_URL: hosted, CALENDAR_PUBLIC_URL: "" }),
    hosted + route,
  );
  assertEquals(
    from({ SUPABASE_URL: "http://kong:8000", CALENDAR_PUBLIC_URL: local }),
    local,
  );
});

Deno.test("what is only for a local server stops a hosted one", () => {
  const value = `{"accounts":"http://a","token":"http://t","api":"http://api"}`;
  const env = {
    get: (name: string) =>
      name === "SUPABASE_URL" ? "https://a-project.example" : value,
  };
  for (
    const [read, name] of [
      [googleHosts, "GOOGLE_HOSTS"],
      [urlFrom, "CALENDAR_PUBLIC_URL"],
    ] as const
  ) {
    const error = assertThrows(() => read(env), Error);
    assertEquals(error.message, `${name} is only for a local server`);
  }
  assertEquals(
    googleHosts({ get: (name) => name === "GOOGLE_HOSTS" ? "" : "https://x" }),
    undefined,
  );
});
