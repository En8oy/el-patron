import { assert, assertEquals, assertRejects } from "@std/assert";
import { createClient } from "@supabase/supabase-js";
import { type Store, supabaseStore } from "./store.ts";

const user = "aaaaaaaa-0000-0000-0000-00000000000a";

/** The store over a database that answers always the same, and what it was asked. */
function start(answer: () => Response) {
  const asked: { name: string; sent: unknown }[] = [];
  const store = supabaseStore(createClient("http://db.example", "key", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: async (input, init) => {
        const request = new Request(input, init);
        asked.push({
          name: new URL(request.url).pathname.replace("/rest/v1/rpc/", ""),
          sent: await request.json(),
        });
        return answer();
      },
    },
  }));
  return { store, asked };
}

/** Each call, with the function and the parameters that it takes in SQL. */
const nothing: [(store: Store) => Promise<void>, string, unknown][] = [
  [
    (store) => store.calendarBegin(user, "h", "v", "r"),
    "calendar_begin",
    { p_user: user, p_state_hash: "h", p_verifier: "v", p_return_to: "r" },
  ],
  [
    (store) => store.calendarConnected(user, "a", "g", "e", "x"),
    "calendar_connected",
    {
      p_user: user,
      p_account_id: "a",
      p_google_id: "g",
      p_email: "e",
      p_access: "x",
    },
  ],
  [
    (store) =>
      store.calendarStoreList(user, "a", [
        { id: "c", google_id: "g", name: "n", is_primary: 1 },
      ]),
    "calendar_store_list",
    {
      p_user: user,
      p_account_id: "a",
      p_calendars: [{ id: "c", google_id: "g", name: "n", is_primary: 1 }],
    },
  ],
  [
    (store) => store.calendarFailed(user, "c", "k"),
    "calendar_failed",
    { p_user: user, p_calendar_id: "c", p_claim: "k" },
  ],
  [
    (store) => store.calendarAccessLost(user, "a", "x"),
    "calendar_access_lost",
    { p_user: user, p_account_id: "a", p_access: "x" },
  ],
  [
    (store) => store.calendarDisconnect(user, "a"),
    "calendar_disconnect",
    { p_user: user, p_account_id: "a" },
  ],
  [
    (store) => store.calendarUndone("u"),
    "calendar_undone",
    { p_id: "u" },
  ],
];

const values: [(store: Store) => Promise<unknown>, unknown, string, unknown][] =
  [
    [
      (store) => store.calendarReturnTo("h"),
      "r",
      "calendar_return_to",
      { p_state_hash: "h" },
    ],
    [
      (store) => store.calendarTakeLogin(user, "h"),
      null,
      "calendar_take_login",
      { p_user: user, p_state_hash: "h" },
    ],
    [
      (store) => store.calendarAccess(user, "a"),
      "x",
      "calendar_access",
      { p_user: user, p_account_id: "a" },
    ],
    [
      (store) => store.calendarGoogleInUse("g"),
      true,
      "calendar_google_in_use",
      { p_google_id: "g" },
    ],
    [
      (store) => store.calendarStoreEvents(user, "c", "k", []),
      false,
      "calendar_store_events",
      { p_user: user, p_calendar_id: "c", p_claim: "k", p_events: [] },
    ],
    [
      (store) => store.calendarChannel(user, "c", "ch", "t", "r", new Date(0)),
      true,
      "calendar_channel",
      {
        p_user: user,
        p_calendar_id: "c",
        p_channel_id: "ch",
        p_token_hash: "t",
        p_resource_id: "r",
        p_expires_at: "1970-01-01T00:00:00.000Z",
      },
    ],
    [
      (store) => store.calendarNoticed("ch", "t", "r"),
      true,
      "calendar_noticed",
      { p_channel_id: "ch", p_token_hash: "t", p_resource_id: "r" },
    ],
  ];

Deno.test("what returns nothing calls its function", async () => {
  for (const [call, name, sent] of nothing) {
    const { store, asked } = start(() => new Response(null, { status: 204 }));
    assertEquals(await call(store), undefined);
    assertEquals(asked, [{ name, sent }]);
  }
});

Deno.test("what returns a value gives it", async () => {
  for (const [call, value, name, sent] of values) {
    const { store, asked } = start(() => Response.json(value));
    assertEquals(await call(store), value);
    assertEquals(asked, [{ name, sent }]);
  }
});

Deno.test("the rows come with the names of here", async () => {
  const account = { user_id: user, account_id: "a", access: "x" };
  const list = start(() => Response.json([account]));
  assertEquals(await list.store.calendarAccountsToList(5), [
    { userId: user, accountId: "a", access: "x" },
  ]);
  assertEquals(await list.store.calendarAccountsOf(user), [
    { accountId: "a", access: "x" },
  ]);
  assertEquals(list.asked, [
    { name: "calendar_accounts_to_list", sent: { p_limit: 5 } },
    { name: "calendar_accounts_of", sent: { p_user: user } },
  ]);

  const row = {
    ...account,
    calendar_id: "c",
    google_id: "g",
    claim: "k",
    channel_id: null,
    resource_id: null,
    channel_expires_at: null,
  };
  const due = start(() =>
    Response.json([row, {
      ...row,
      channel_id: "ch",
      resource_id: "r",
      channel_expires_at: "2027-01-01T00:00:00+00:00",
    }])
  );
  const claimed = {
    userId: user,
    calendarId: "c",
    accountId: "a",
    googleId: "g",
    access: "x",
    claim: "k",
    channel: null,
  };
  assertEquals(await due.store.calendarClaim(20), [claimed, {
    ...claimed,
    channel: {
      id: "ch",
      resourceId: "r",
      expiresAt: new Date("2027-01-01T00:00:00Z"),
    },
  }]);
  await due.store.calendarClaim(1, user);
  assertEquals(due.asked, [
    { name: "calendar_claim", sent: { p_limit: 20 } },
    { name: "calendar_claim", sent: { p_limit: 1, p_user: user } },
  ]);

  const undo = start(() =>
    Response.json([{
      id: "u",
      access: "x",
      channels: [{ channel_id: "ch", resource_id: "r" }],
      revoke: true,
    }])
  );
  assertEquals(await undo.store.calendarToUndo(3), [{
    id: "u",
    access: "x",
    channels: [{ id: "ch", resourceId: "r" }],
    revoke: true,
  }]);
  assertEquals(undo.asked, [{
    name: "calendar_to_undo",
    sent: { p_limit: 3 },
  }]);
});

Deno.test("an error has the function and its code, not what was sent", async () => {
  const { store } = start(() =>
    Response.json({
      code: "23505",
      message: "the-access",
      details: "the-access",
    }, {
      status: 409,
    })
  );
  const error = await assertRejects(
    () => store.calendarConnected(user, "a", "g", "e", "the-access"),
    Error,
    "calendar_connected failed: 23505",
  );
  assert(!Deno.inspect(error).includes("the-access"));
});
