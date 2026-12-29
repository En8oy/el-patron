import { hash, randomToken } from "./secrets.ts";

/** A calendar of the false Google. Its events are as Google's API gives them. */
export type FakeCalendar = {
  id: string;
  summary?: string;
  summaryOverride?: string;
  primary?: boolean;
  accessRole?: string;
  events: Record<string, unknown>[];
  /** It does not admit notices. */
  noPush?: boolean;
};

export type FakeAccount = {
  sub: string;
  email: string;
  calendars: FakeCalendar[];
};

export type FakeChannel = {
  id: string;
  token: string;
  address: string;
  resourceId: string;
  calendar: string;
  expiration: number;
};

/** A Google in memory for the tests: `fetch` for a client, or `handle` for a server. */
export class FakeGoogle {
  readonly clientId = "client-id";
  readonly clientSecret = "client-secret";
  readonly channels = new Map<string, FakeChannel>();
  /** The accesses that were taken back. */
  readonly revoked: string[] = [];
  /** What was asked, in order. */
  readonly requests: { method: string; url: URL }[] = [];
  /** The most that a page of a list has. */
  pageSize = Infinity;
  /** Answers in place of Google when it gives something, to try the failures. */
  instead?: (
    url: URL,
  ) => Response | undefined | Promise<Response | undefined>;

  #codes = new Map<
    string,
    { account: FakeAccount; page: URLSearchParams; scope: string }
  >();
  #refresh = new Map<string, FakeAccount>();
  #access = new Map<string, FakeAccount>();

  readonly fetch: typeof fetch = (input, init) =>
    this.handle(new Request(input, init));

  /** The person accepts on the page of Google. Gives the address that it returns to. */
  accept(pageUrl: string, account: FakeAccount, scopes?: string[]): URL {
    const page = new URL(pageUrl).searchParams;
    const code = randomToken();
    this.#codes.set(code, {
      account,
      page,
      scope: scopes?.join(" ") ?? page.get("scope")!,
    });
    const back = new URL(page.get("redirect_uri")!);
    back.searchParams.set("state", page.get("state")!);
    back.searchParams.set("code", code);
    return back;
  }

  async handle(request: Request): Promise<Response> {
    const url = new URL(request.url);
    this.requests.push({ method: request.method, url });
    const instead = await this.instead?.(url);
    if (instead) return instead;

    const route = `${request.method} ${url.pathname}`;
    if (route === "POST /token") return this.#token(await form(request));
    if (route === "POST /revoke") return this.#revoke(await form(request));

    const access = request.headers.get("authorization")?.replace("Bearer ", "");
    const account = this.#access.get(access ?? "");
    if (!account) return refusal(401, "authError");
    if (route === "GET /calendar/v3/users/me/calendarList") {
      return this.#page(
        url,
        "calendar#calendarList",
        account.calendars.map(({ events: _, noPush: __, ...rest }) => rest),
      );
    }
    if (route === "POST /calendar/v3/channels/stop") {
      const { id, resourceId } = await request.json();
      if (this.channels.get(id)?.resourceId !== resourceId) {
        return refusal(404, "notFound");
      }
      this.channels.delete(id);
      return new Response(null, { status: 204 });
    }
    const [, id, watch] = url.pathname.match(
      /^\/calendar\/v3\/calendars\/([^/]+)\/events(\/watch)?$/,
    ) ?? [];
    const calendar = account.calendars.find((one) =>
      one.id === decodeURIComponent(id ?? "")
    );
    if (!calendar) return refusal(404, "notFound");
    if (request.method === "GET" && !watch) {
      const most = Number(url.searchParams.get("maxAttendees") ?? Infinity);
      return this.#page(
        url,
        "calendar#events",
        calendar.events.map((event) => withAttendees(event, most)),
      );
    }
    if (request.method === "POST" && watch) {
      return this.#watch(calendar, await request.json());
    }
    return refusal(404, "notFound");
  }

  async #token(sent: URLSearchParams): Promise<Response> {
    if (
      sent.get("client_id") !== this.clientId ||
      sent.get("client_secret") !== this.clientSecret
    ) {
      return Response.json({ error: "invalid_client" }, { status: 401 });
    }
    const lost = () =>
      Response.json({ error: "invalid_grant" }, { status: 400 });
    if (sent.get("grant_type") === "refresh_token") {
      const account = this.#refresh.get(sent.get("refresh_token") ?? "");
      return account
        ? Response.json({ access_token: this.#newAccess(account) })
        : lost();
    }
    const code = sent.get("code") ?? "";
    const given = this.#codes.get(code);
    this.#codes.delete(code);
    if (
      sent.get("grant_type") !== "authorization_code" || !given ||
      sent.get("redirect_uri") !== given.page.get("redirect_uri") ||
      await challengeOf(sent.get("code_verifier") ?? "") !==
        given.page.get("code_challenge")
    ) return lost();
    const refresh = `1//${randomToken()}`;
    this.#refresh.set(refresh, given.account);
    const { sub, email } = given.account;
    return Response.json({
      access_token: this.#newAccess(given.account),
      refresh_token: refresh,
      scope: given.scope,
      id_token: `e30.${
        base64Url(new TextEncoder().encode(JSON.stringify({ sub, email })))
      }.signature`,
    });
  }

  #newAccess(account: FakeAccount): string {
    const access = randomToken();
    this.#access.set(access, account);
    return access;
  }

  /** As Google does, it takes back every access to the account. */
  #revoke(sent: URLSearchParams): Response {
    const refresh = sent.get("token") ?? "";
    const account = this.#refresh.get(refresh);
    if (!account) {
      return Response.json({ error: "invalid_token" }, { status: 400 });
    }
    this.revoked.push(refresh);
    for (const tokens of [this.#refresh, this.#access]) {
      for (const [token, owner] of tokens) {
        if (owner === account) tokens.delete(token);
      }
    }
    return Response.json({});
  }

  #page(url: URL, kind: string, all: unknown[]): Response {
    const from = Number(url.searchParams.get("pageToken") ?? 0);
    const to = from +
      Math.min(
        this.pageSize,
        Number(url.searchParams.get("maxResults") ?? 100),
      );
    const page = {
      kind,
      items: all.slice(from, to),
      ...(to < all.length ? { nextPageToken: `${to}` } : {}),
    };
    const fields = url.searchParams.get("fields");
    return Response.json(fields === null ? page : only(page, fields));
  }

  #watch(
    calendar: FakeCalendar,
    asked: { id: string; token: string; address: string },
  ): Response {
    if (calendar.noPush) {
      return refusal(400, "pushNotSupportedForRequestedResource");
    }
    const { id, token, address } = asked;
    const resourceId = `resource of ${calendar.id}`;
    const expiration = Date.now() + 7 * 24 * 60 * 60 * 1000;
    this.channels.set(id, {
      id,
      token,
      address,
      resourceId,
      calendar: calendar.id,
      expiration,
    });
    return Response.json({
      kind: "api#channel",
      id,
      resourceId,
      expiration: `${expiration}`,
    });
  }
}

/** With more attendees than asked, Google gives only the person. */
function withAttendees(event: Record<string, unknown>, most: number) {
  const attendees = event.attendees as { self?: boolean }[] | undefined;
  return attendees && attendees.length > most
    ? {
      ...event,
      attendeesOmitted: true,
      attendees: attendees.filter((one) => one.self),
    }
    : event;
}

/** What `fields` asks of a value, as `a,b(c,d)`. */
function only(value: unknown, fields: string): unknown {
  if (Array.isArray(value)) return value.map((one) => only(one, fields));
  if (typeof value !== "object" || value === null) return value;
  const all = value as Record<string, unknown>;
  const given: Record<string, unknown> = {};
  // A name, and what is asked of it, with at most two more levels of parentheses.
  const parts = fields.matchAll(
    /(\w+)(?:\(((?:[^()]|\((?:[^()]|\([^()]*\))*\))*)\))?/g,
  );
  for (const [, name, inside] of parts) {
    if (name in all) {
      given[name] = inside ? only(all[name], inside) : all[name];
    }
  }
  return given;
}

/** An error with the shape of those of the Calendar API. */
export function refusal(status: number, reason: string): Response {
  return Response.json({
    error: { code: status, message: reason, errors: [{ reason }] },
  }, { status });
}

/** The PKCE challenge of a verifier. */
export async function challengeOf(verifier: string): Promise<string> {
  const hex = await hash(verifier);
  return base64Url(
    Uint8Array.from(hex.match(/../g)!, (byte) => parseInt(byte, 16)),
  );
}

async function form(request: Request): Promise<URLSearchParams> {
  return new URLSearchParams(await request.text());
}

function base64Url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll(
    "/",
    "_",
  ).replaceAll("=", "");
}
