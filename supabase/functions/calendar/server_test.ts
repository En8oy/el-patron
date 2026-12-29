/**
 * The whole server with a false Google: the function in the runtime of Supabase, by
 * HTTP, over the local database. The other tests have no server, so this one runs
 * apart, with `deno task test:server`.
 */
import { assert, assertEquals } from "@std/assert";
import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { type FakeAccount, FakeGoogle } from "./fake_google.ts";
import type { Hosts } from "./google.ts";
import { randomToken } from "./secrets.ts";

type Rows = Record<string, Record<string, unknown>[]>;
type Local = { api: string; publicKey: string; secretKey: string };

const cli = "supabase@3.7.0";
const app = "dev.elpatron.app://calendar";
const second = 1000;
/** For each request, as `until` only looks at the time between two of them. */
const longestRequest = 10 * second;
const longestEnd = 15 * second;
/** Of the secrets that the test puts in the Vault, to know them. */
const mark = "from server_test.ts";

Deno.test("a person connects, sees what changes, chooses and leaves", async (t) => {
  const local = await findServer();
  const fake = new FakeGoogle();
  const ana: FakeAccount = {
    sub: crypto.randomUUID(),
    email: "ana@gmail.example",
    calendars: [
      {
        id: "ana@gmail.example",
        primary: true,
        events: [event("dentist", "Dentist", 10), event("lunch", "Lunch", 14)],
      },
      { id: "work", summary: "Work", events: [event("plan", "Planning", 9)] },
    ],
  };
  await using google = serveGoogle(fake, ana);
  const tickKey = randomToken();
  await using calendar = await serveFunction(local, tickKey, {
    accounts: `http://127.0.0.1:${google.port}`,
    token: `http://host.docker.internal:${google.port}`,
    api: `http://host.docker.internal:${google.port}`,
  }, fake);
  await using database = await openDatabase();
  await using people = peopleOf(local);

  /** Without the steps before, the next ones only add noise. */
  const step = async (name: string, run: () => Promise<void>) => {
    if (await t.step(name, run)) return;
    calendar.failed = true;
    throw new Error(`It stopped at: ${name}`);
  };

  /** The channel of a calendar, once the server also knows it. */
  const openChannel = (id: string) =>
    until(`the channel of ${id}`, async () => {
      const channel = [...fake.channels.values()].find((one) =>
        one.calendar === id
      );
      return channel && await database.hasChannel(channel.id) && channel;
    });

  const first = await people.add();
  const other = await people.add();
  let main = "";
  let work = "";

  await step("connecting brings the main calendar and its events", async () => {
    const asked = await calendar.call("connect", first, { returnTo: app });
    assertEquals(asked.status, 200);
    const { url, state } = await asked.json();
    const accepted = await request(url, { redirect: "manual" });
    await accepted.body?.cancel();
    const returned = await request(accepted.headers.get("location")!, {
      redirect: "manual",
    });
    await returned.body?.cancel();
    assertEquals(returned.status, 302);
    const back = new URL(returned.headers.get("location")!);
    assert(back.href.startsWith(`${app}?`));
    assertEquals(back.searchParams.get("state"), state);
    const code = back.searchParams.get("code");
    const finished = await calendar.call("finish", first, { state, code });
    assertEquals(finished.status, 200);
    const { accountId } = await finished.json();

    // The list is there with the answer. The reading goes on after it.
    const { calendar_accounts, calendars, calendar_choices } = await pull(
      first,
    );
    assertEquals(
      calendar_accounts.map(({ id, email, state }) => [id, email, state]),
      [[accountId, ana.email, "connected"]],
    );
    main = `${calendars.find((one) => one.is_primary === 1)?.id}`;
    work = `${calendars.find((one) => one.name === "Work")?.id}`;
    assertEquals(calendars.length, 2);
    assertEquals(
      calendar_choices.map(({ id, is_on, mode }) => [id, is_on, mode]),
      [[main, 1, "notification"]],
    );
    const events = await until("the events of the main calendar", async () => {
      const { calendar_events } = await pull(first);
      return calendar_events.length > 0 && calendar_events;
    });
    assertEquals(
      events.map((one) => [one.calendar_id, one.name, instant(one.starts_at)])
        .sort(),
      [[main, "Dentist", at(10)], [main, "Lunch", at(14)]],
    );
  });

  await step("a notice brings an event that was moved", async () => {
    const channel = await openChannel("ana@gmail.example");
    ana.calendars[0].events[0] = event("dentist", "Dentist", 16);
    // As Google does it: without a session, and to the address that it was given.
    const answer = await request(channel.address, {
      method: "POST",
      headers: {
        "x-goog-channel-id": channel.id,
        "x-goog-channel-token": channel.token,
        "x-goog-resource-id": channel.resourceId,
        "x-goog-resource-state": "exists",
      },
    });
    await answer.body?.cancel();
    assertEquals(answer.status, 200);
    await until("the new time of the event", async () => {
      const { calendar_events } = await pull(first);
      const moved = calendar_events.find(({ name }) => name === "Dentist");
      return instant(moved?.starts_at) === at(16);
    });
  });

  await step(
    "turning a calendar on reads it, without anyone calling",
    async () => {
      // Until here the database could not call, so what was read did not come from it.
      await database.letCall(tickKey);
      await choose(first, work, 1);
      await until("the events of the other calendar", async () => {
        const { calendar_events } = await pull(first);
        return calendar_events.some(({ name }) => name === "Planning");
      });
      await openChannel("work");
    },
  );

  await step("turning a calendar off takes its events away", async () => {
    await choose(first, main, 0);
    const { calendar_events } = await pull(first);
    assertEquals(calendar_events.map(({ name }) => name), ["Planning"]);
  });

  await step("someone else sees nothing", async () => {
    const rows = await pull(other, { deleted: true });
    assert("calendar_events" in rows);
    assertEquals(Object.values(rows).flat(), []);
  });

  await step(
    "deleting the account takes the access back from Google",
    async () => {
      assertEquals(fake.revoked, []);
      assert(fake.channels.size > 0);
      const { error } = await first.rpc("delete_account");
      assertEquals(error, null);
      assertEquals(await calendar.tick(), 200);
      await until(
        "the access taken back",
        () => Promise.resolve(fake.revoked.length > 0),
      );
      assertEquals(fake.revoked.length, 1);
      assertEquals(fake.channels.size, 0);
    },
  );
});

/** `fetch`, which gives up when it takes too long. */
const request: typeof fetch = (input, init) => {
  const limit = AbortSignal.timeout(longestRequest);
  return fetch(input, {
    ...init,
    signal: init?.signal ? AbortSignal.any([init.signal, limit]) : limit,
  });
};

/** The address and the keys of the local Supabase, asked to it. */
async function findServer(): Promise<Local> {
  const { success, stdout } = await new Deno.Command("npx", {
    args: ["--yes", cli, "status", "-o", "json"],
    stderr: "null",
  }).output();
  const text = new TextDecoder().decode(stdout);
  if (!success || !text.includes("{")) {
    throw new Error(
      "The local Supabase is not running. Start it from the root of the " +
        `repository, with Docker running: npx ${cli} start`,
    );
  }
  const status = JSON.parse(text.slice(text.indexOf("{")));
  return {
    api: status.API_URL,
    publicKey: status.PUBLISHABLE_KEY,
    secretKey: status.SECRET_KEY,
  };
}

/** The false Google, where a container also reaches it. Whoever opens its page accepts. */
function serveGoogle(fake: FakeGoogle, account: FakeAccount) {
  const server = Deno.serve(
    { hostname: "0.0.0.0", port: 0, onListen: () => {} },
    (request) =>
      new URL(request.url).pathname === "/o/oauth2/v2/auth"
        ? Response.redirect(fake.accept(request.url, account))
        : fake.handle(request),
  );
  return {
    port: server.addr.port,
    [Symbol.asyncDispose]: () => server.shutdown(),
  };
}

/** Runs the function in the local Supabase, with keys that only live here. */
async function serveFunction(
  { api }: Local,
  tickKey: string,
  hosts: Hosts,
  { clientId, clientSecret }: FakeGoogle,
) {
  const address = `${api}/functions/v1/calendar`;
  const secrets = {
    GOOGLE_CLIENT_ID: clientId,
    GOOGLE_CLIENT_SECRET: clientSecret,
    GOOGLE_HOSTS: JSON.stringify(hosts),
    CALENDAR_ACCESS_KEY: btoa(
      String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
    ),
    CALENDAR_TICK_KEY: tickKey,
    CALENDAR_PUBLIC_URL: address,
  };
  // Outside the repository, and only for this user.
  const file = await Deno.makeTempFile({ suffix: ".env" });
  await Deno.writeTextFile(
    file,
    Object.entries(secrets).map(([name, value]) => `${name}=${value}\n`)
      .join(""),
  );
  const process = new Deno.Command("npx", {
    args: ["--yes", cli, "functions", "serve", "--env-file", file],
    // npx gives a signal only to its shell. Bash becomes the command, but others,
    // as the sh of Ubuntu, wait for it and do not pass the signal on.
    env: { npm_config_script_shell: "bash" },
    stdin: "null",
    stdout: "piped",
    stderr: "piped",
  }).spawn();
  const logs = [gather(process.stdout), gather(process.stderr)];
  let ended = false;
  process.status.then(() => ended = true);

  const server = {
    /** To show its log at the end. */
    failed: false,
    /** Does as the task of the database. Gives the status. */
    async tick(): Promise<number> {
      const answer = await request(`${address}/tick`, {
        method: "POST",
        headers: { "x-calendar-key": tickKey },
      });
      await answer.body?.cancel();
      return answer.status;
    },
    /** Calls with the session of a person. */
    async call(route: string, person: SupabaseClient, body: unknown) {
      const { data } = await person.auth.getSession();
      return await request(`${address}/${route}`, {
        method: "POST",
        headers: { authorization: `Bearer ${data.session!.access_token}` },
        body: JSON.stringify(body),
      });
    },
    async [Symbol.asyncDispose]() {
      const left = Promise.all([process.status, ...logs.map((log) => log.end)]);
      try {
        if (!ended) process.kill("SIGINT");
      } finally {
        await Deno.remove(file);
      }
      if (!await within(longestEnd, left)) {
        if (!ended) process.kill("SIGKILL");
        // What npx started can go on, and keep them open.
        for (const log of logs) await log.stop();
        await left;
        console.error("`supabase functions serve` did not end when asked to");
      }
      if (server.failed) {
        console.error(logs.map((log) => log.text()).join("\n"));
      }
    },
  };
  try {
    // Only this function takes the key. An earlier one may still be there.
    await until("the function to start", async () => {
      if (ended) throw new Error("`supabase functions serve` ended by itself");
      return await server.tick().catch(() => 0) === 200;
    }, 90 * second);
  } catch (error) {
    server.failed = true;
    await server[Symbol.asyncDispose]();
    throw error;
  }
  return server;
}

/** Keeps what a process writes, also if it never ends. */
function gather(stream: ReadableStream<Uint8Array<ArrayBuffer>>) {
  const reader = stream.pipeThrough(new TextDecoderStream()).getReader();
  let text = "";
  const read = async () => {
    for (let part = await reader.read(); !part.done;) {
      text += part.value;
      part = await reader.read();
    }
  };
  return { text: () => text, end: read(), stop: () => reader.cancel() };
}

/** Whether something ends before a limit. */
async function within(
  limit: number,
  work: Promise<unknown>,
): Promise<boolean> {
  let timer;
  const late = new Promise<boolean>((resolve) => {
    timer = setTimeout(() => resolve(false), limit);
  });
  try {
    return await Promise.race([work.then(() => true), late]);
  } finally {
    clearTimeout(timer);
  }
}

/** The local database, where the API does not reach. It leaves without what the test left there. */
async function openDatabase() {
  const clean = `delete from vault.secrets where description = '${mark}';`;
  // Of a test that was interrupted.
  const start = await sql(`${clean} select now();`);
  return {
    /** Gives the database what it needs to call the function. */
    letCall: (tickKey: string) =>
      sql(`
        select vault.create_secret('http://kong:8000/functions/v1/calendar/tick', 'calendar_url', '${mark}');
        select vault.create_secret('${tickKey}', 'calendar_key', '${mark}');
      `),
    hasChannel: async (id: string) =>
      await sql(
        `select 1 from private.calendar_watches where channel_id = '${id}';`,
      ) === "1",
    // What is left to undo in Google does not have the id of its person.
    [Symbol.asyncDispose]: async () => {
      await sql(
        `${clean} delete from private.calendar_undos where created_at >= '${start}';`,
      );
    },
  };
}

async function sql(text: string): Promise<string> {
  const process = new Deno.Command("docker", {
    args: [
      ..."exec -i supabase_db_el-patron psql -U postgres -qAt".split(" "),
      // Terse, as the rest of an error has what was sent.
      ..."-v ON_ERROR_STOP=1 -v VERBOSITY=terse".split(" "),
    ],
    stdin: "piped",
    stdout: "piped",
    stderr: "piped",
  }).spawn();
  const writer = process.stdin.getWriter();
  await writer.write(new TextEncoder().encode(text));
  await writer.close();
  const { success, stdout, stderr } = await process.output();
  if (!success) throw new Error(new TextDecoder().decode(stderr));
  return new TextDecoder().decode(stdout).trim();
}

/** Creates people, who are removed at the end. */
function peopleOf({ api, publicKey, secretKey }: Local) {
  const auth = { persistSession: false, autoRefreshToken: false };
  const global = { fetch: request };
  const admin = createClient(api, secretKey, { auth, global });
  const ids: string[] = [];
  const remove = async (id: string) => {
    const { error } = await admin.auth.admin.deleteUser(id);
    // One who deleted their account is no longer there.
    if (error && error.status !== 404) throw error;
  };
  return {
    /** A client where someone new signed in. */
    async add(): Promise<SupabaseClient> {
      const email = `${crypto.randomUUID()}@example.com`;
      const password = randomToken();
      const { data, error } = await admin.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
      });
      if (error) throw error;
      ids.push(data.user.id);
      const client = createClient(api, publicKey, { auth, global });
      const { error: refused } = await client.auth.signInWithPassword({
        email,
        password,
      });
      if (refused) throw refused;
      return client;
    },
    [Symbol.asyncDispose]: async () => {
      const results = await Promise.allSettled(ids.map(remove));
      const failed = results.find((result) => result.status === "rejected");
      if (failed) throw failed.reason;
    },
  };
}

/** Everything that a new device of that person gets, without what is deleted. */
async function pull(
  person: SupabaseClient,
  { deleted = false } = {},
): Promise<Rows> {
  const { data, error } = await person.rpc("pull_changes", {
    p_version: 5,
    p_since: 0,
  });
  if (error) throw error;
  return Object.fromEntries(
    Object.entries(data.rows as Rows).map(([table, rows]) => [
      table,
      rows.filter((row) => deleted || row.deleted_at === null),
    ]),
  );
}

/** The person turns a calendar on or off in the app. */
async function choose(person: SupabaseClient, id: string, isOn: 0 | 1) {
  const { data, error } = await person.rpc("push_changes", {
    p_version: 5,
    p_changes: {
      calendar_choices: [{
        id,
        updated_at: new Date().toISOString(),
        deleted_at: null,
        is_on: isOn,
        mode: "notification",
        warning_minutes: null,
      }],
    },
  });
  if (error) throw error;
  // What the server does not take comes back.
  assertEquals(data, {});
}

/** Looks until there is something, for at most a time. */
async function until<T>(
  what: string,
  look: () => Promise<T | false | undefined>,
  limit = 10 * second,
): Promise<T> {
  const end = Date.now() + limit;
  while (Date.now() < end) {
    const found = await look();
    if (found) return found;
    await new Promise((resolve) => setTimeout(resolve, 50));
  }
  throw new Error(`${what} did not come in ${limit / second} seconds`);
}

/** An hour of tomorrow, in UTC. */
function at(hour: number): string {
  const time = new Date(Date.now() + 24 * 60 * 60 * second);
  time.setUTCHours(hour, 0, 0, 0);
  return time.toISOString();
}

/** The database writes the same instant in another way. */
function instant(time: unknown): string | null {
  return time ? new Date(`${time}`).toISOString() : null;
}

/** An event of an hour, as Google's API gives it. */
function event(id: string, summary: string, hour: number) {
  return {
    id,
    summary,
    start: { dateTime: at(hour) },
    end: { dateTime: at(hour + 1) },
  };
}
