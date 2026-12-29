import type { SupabaseClient } from "@supabase/supabase-js";
import type { StoredEvent } from "./google.ts";

/** A calendar as calendar_store_list takes it. */
export type ListedCalendar = {
  id: string;
  google_id: string;
  name: string;
  is_primary: 0 | 1;
};

export type Channel = { id: string; resourceId: string };

/** A calendar to read, until its claim expires. */
export type ClaimedCalendar = {
  userId: string;
  calendarId: string;
  accountId: string;
  googleId: string;
  access: string;
  claim: string;
  channel: Channel & { expiresAt: Date } | null;
};

/** What is left to undo in Google. */
export type Undo = {
  id: string;
  access: string;
  channels: Channel[];
  revoke: boolean;
};

/** The SQL functions of the calendars, which say what each one does. Every `access` is encrypted. */
export interface Store {
  calendarBegin(
    user: string,
    stateHash: string,
    verifier: string,
    returnTo: string,
  ): Promise<void>;
  calendarReturnTo(stateHash: string): Promise<string | null>;
  calendarTakeLogin(user: string, stateHash: string): Promise<string | null>;
  calendarConnected(
    user: string,
    accountId: string,
    googleId: string,
    email: string,
    access: string,
  ): Promise<void>;
  calendarStoreList(
    user: string,
    accountId: string,
    calendars: ListedCalendar[],
  ): Promise<void>;
  calendarAccountsToList(
    limit: number,
  ): Promise<{ userId: string; accountId: string; access: string }[]>;
  calendarAccountsOf(
    user: string,
  ): Promise<{ accountId: string; access: string }[]>;
  calendarGoogleInUse(googleId: string): Promise<boolean>;
  calendarAccess(user: string, accountId: string): Promise<string | null>;
  calendarClaim(limit: number, user?: string): Promise<ClaimedCalendar[]>;
  calendarStoreEvents(
    user: string,
    calendarId: string,
    claim: string,
    events: StoredEvent[],
  ): Promise<boolean>;
  calendarFailed(
    user: string,
    calendarId: string,
    claim: string,
  ): Promise<void>;
  calendarAccessLost(
    user: string,
    accountId: string,
    access: string,
  ): Promise<void>;
  calendarChannel(
    user: string,
    calendarId: string,
    channelId: string,
    tokenHash: string,
    resourceId: string,
    expiresAt: Date,
  ): Promise<boolean>;
  calendarNoticed(
    channelId: string,
    tokenHash: string,
    resourceId: string,
  ): Promise<boolean>;
  calendarDisconnect(user: string, accountId: string): Promise<void>;
  calendarToUndo(limit: number): Promise<Undo[]>;
  calendarUndone(id: string): Promise<void>;
}

type AccountRow = { user_id: string; account_id: string; access: string };
type ClaimedRow = AccountRow & {
  calendar_id: string;
  google_id: string;
  claim: string;
  channel_id: string | null;
  resource_id: string | null;
  channel_expires_at: string | null;
};
type UndoRow = {
  id: string;
  access: string;
  channels: { channel_id: string; resource_id: string }[];
  revoke: boolean;
};

/** The store over the database. The client has to use the secret key. */
export function supabaseStore(client: SupabaseClient): Store {
  async function call<T>(name: string, sent: Record<string, unknown>) {
    const { data, error } = await client.rpc(name, sent);
    // Only the code: the message can have what was sent.
    if (error) throw new Error(`${name} failed: ${error.code}`);
    return data as T;
  }
  async function run(name: string, sent: Record<string, unknown>) {
    await call(name, sent);
  }

  return {
    calendarBegin: (user, stateHash, verifier, returnTo) =>
      run("calendar_begin", {
        p_user: user,
        p_state_hash: stateHash,
        p_verifier: verifier,
        p_return_to: returnTo,
      }),
    calendarReturnTo: (stateHash) =>
      call("calendar_return_to", { p_state_hash: stateHash }),
    calendarTakeLogin: (user, stateHash) =>
      call("calendar_take_login", { p_user: user, p_state_hash: stateHash }),
    calendarConnected: (user, accountId, googleId, email, access) =>
      run("calendar_connected", {
        p_user: user,
        p_account_id: accountId,
        p_google_id: googleId,
        p_email: email,
        p_access: access,
      }),
    calendarStoreList: (user, accountId, calendars) =>
      run("calendar_store_list", {
        p_user: user,
        p_account_id: accountId,
        p_calendars: calendars,
      }),
    calendarAccountsToList: async (limit) => {
      const rows = await call<AccountRow[]>("calendar_accounts_to_list", {
        p_limit: limit,
      });
      return rows.map((row) => ({
        userId: row.user_id,
        accountId: row.account_id,
        access: row.access,
      }));
    },
    calendarAccountsOf: async (user) => {
      const rows = await call<Omit<AccountRow, "user_id">[]>(
        "calendar_accounts_of",
        { p_user: user },
      );
      return rows.map((row) => ({
        accountId: row.account_id,
        access: row.access,
      }));
    },
    calendarGoogleInUse: (googleId) =>
      call("calendar_google_in_use", { p_google_id: googleId }),
    calendarAccess: (user, accountId) =>
      call("calendar_access", { p_user: user, p_account_id: accountId }),
    calendarClaim: async (limit, user) => {
      const rows = await call<ClaimedRow[]>("calendar_claim", {
        p_limit: limit,
        p_user: user,
      });
      return rows.map((row) => ({
        userId: row.user_id,
        calendarId: row.calendar_id,
        accountId: row.account_id,
        googleId: row.google_id,
        access: row.access,
        claim: row.claim,
        // calendar_channel writes the three together.
        channel: row.channel_id === null ? null : {
          id: row.channel_id,
          resourceId: row.resource_id!,
          expiresAt: new Date(row.channel_expires_at!),
        },
      }));
    },
    calendarStoreEvents: (user, calendarId, claim, events) =>
      call("calendar_store_events", {
        p_user: user,
        p_calendar_id: calendarId,
        p_claim: claim,
        p_events: events,
      }),
    calendarFailed: (user, calendarId, claim) =>
      run("calendar_failed", {
        p_user: user,
        p_calendar_id: calendarId,
        p_claim: claim,
      }),
    calendarAccessLost: (user, accountId, access) =>
      run("calendar_access_lost", {
        p_user: user,
        p_account_id: accountId,
        p_access: access,
      }),
    calendarChannel: (
      user,
      calendarId,
      channelId,
      tokenHash,
      resourceId,
      expiresAt,
    ) =>
      call("calendar_channel", {
        p_user: user,
        p_calendar_id: calendarId,
        p_channel_id: channelId,
        p_token_hash: tokenHash,
        p_resource_id: resourceId,
        p_expires_at: expiresAt.toISOString(),
      }),
    calendarNoticed: (channelId, tokenHash, resourceId) =>
      call("calendar_noticed", {
        p_channel_id: channelId,
        p_token_hash: tokenHash,
        p_resource_id: resourceId,
      }),
    calendarDisconnect: (user, accountId) =>
      run("calendar_disconnect", { p_user: user, p_account_id: accountId }),
    calendarToUndo: async (limit) => {
      const rows = await call<UndoRow[]>("calendar_to_undo", {
        p_limit: limit,
      });
      return rows.map(({ channels, ...row }) => ({
        ...row,
        channels: channels.map((one) => ({
          id: one.channel_id,
          resourceId: one.resource_id,
        })),
      }));
    },
    calendarUndone: (id) => run("calendar_undone", { p_id: id }),
  };
}
