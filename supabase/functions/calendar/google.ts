import { fromBase64Url } from "./secrets.ts";

/** A row of calendar_events, without what the database fills in. */
export type StoredEvent = {
  id: string;
  series_id: string | null;
  name: string | null;
  place: string | null;
  all_day: 0 | 1;
  starts_at: string | null;
  ends_at: string | null;
  first_day: string | null;
  last_day: string | null;
};

/** Google no longer accepts the access: the person has to connect again. */
export class AccessLost extends Error {
  override name = "AccessLost";
}

/** The calendar does not admit notices. */
export class NoPush extends Error {
  override name = "NoPush";
}

/** Google answered with an error. */
class Refused extends Error {
  override name = "Refused";
  constructor(what: string, readonly status: number, readonly reason: string) {
    super(`Google answered ${status} ${reason} to ${what}`);
  }
}

/** Where Google is. */
export type Hosts = { accounts: string; token: string; api: string };
type Body = Record<string, unknown>;
type GoogleCalendar = {
  id: string;
  summary?: string;
  summaryOverride?: string;
  primary?: boolean;
};
type GoogleTime = { date?: string; dateTime?: string };
type GoogleEvent = {
  id: string;
  status?: string;
  eventType?: string;
  summary?: string;
  location?: string;
  recurringEventId?: string;
  start?: GoogleTime;
  end?: GoogleTime;
  endTimeUnspecified?: boolean;
  attendees?: { self?: boolean; responseStatus?: string }[];
};

const scopes = [
  "openid",
  "email",
  "https://www.googleapis.com/auth/calendar.events.readonly",
  "https://www.googleapis.com/auth/calendar.calendarlist.readonly",
];
const timeLimit = 20_000;
const longestText = 1000;

/** Talks to Google. No error has in its message what was sent or received. */
export class Google {
  readonly #clientId: string;
  readonly #clientSecret: string;
  readonly #fetch: typeof fetch;
  readonly #hosts: Hosts;
  readonly #isReal: boolean;

  constructor(
    o: {
      clientId: string;
      clientSecret: string;
      fetch?: typeof fetch;
      hosts?: Hosts;
    },
  ) {
    this.#clientId = o.clientId;
    this.#clientSecret = o.clientSecret;
    this.#fetch = o.fetch ?? fetch;
    this.#isReal = !o.hosts;
    this.#hosts = o.hosts ?? {
      accounts: "https://accounts.google.com",
      token: "https://oauth2.googleapis.com",
      api: "https://www.googleapis.com",
    };
  }

  /** The page where the person gives access. */
  pageUrl(
    o: { state: string; challenge: string; redirectUri: string },
  ): string {
    const query = new URLSearchParams({
      client_id: this.#clientId,
      redirect_uri: o.redirectUri,
      response_type: "code",
      scope: scopes.join(" "),
      access_type: "offline",
      // Without asking again, Google gives the lasting access only the first time.
      prompt: "consent select_account",
      state: o.state,
      code_challenge: o.challenge,
      code_challenge_method: "S256",
    });
    return `${this.#hosts.accounts}/o/oauth2/v2/auth?${query}`;
  }

  /** Changes the code of the page for the access. `scopes` are the granted ones. */
  async exchange(
    code: string,
    verifier: string,
    redirectUri: string,
  ): Promise<
    { sub: string; email: string; refreshToken: string; scopes: string[] }
  > {
    const body = await this.#token("exchange", {
      grant_type: "authorization_code",
      code,
      code_verifier: verifier,
      redirect_uri: redirectUri,
    });
    const { sub, email } = payload(body.id_token);
    const { refresh_token: refreshToken, scope } = body;
    if (
      typeof sub !== "string" || typeof email !== "string" ||
      typeof refreshToken !== "string" || typeof scope !== "string"
    ) throw incomplete("exchange");
    return { sub, email, refreshToken, scopes: scope.split(" ") };
  }

  /** A new access token, which lasts about an hour. */
  async accessToken(refreshToken: string): Promise<string> {
    const { access_token: token } = await this.#token("refresh", {
      grant_type: "refresh_token",
      refresh_token: refreshToken,
    });
    if (typeof token !== "string") throw incomplete("refresh");
    return token;
  }

  async calendars(
    token: string,
  ): Promise<{ googleId: string; name: string; isPrimary: boolean }[]> {
    const items = await this.#list<GoogleCalendar>(
      "calendars",
      token,
      "users/me/calendarList",
      "id,summary,summaryOverride,primary",
      {
        maxResults: "250",
      },
    );
    return items.map((item) => ({
      googleId: item.id,
      name: shortText(item.summaryOverride) ?? shortText(item.summary) ??
        item.id,
      isPrimary: item.primary === true,
    }));
  }

  /** The events that touch the window, one for each date of a series: all, or an error. */
  async events(
    token: string,
    googleId: string,
    calendarId: string,
    from: Date,
    to: Date,
  ): Promise<StoredEvent[]> {
    const items = await this.#list<GoogleEvent>(
      "events",
      token,
      eventsPath(googleId),
      "id,status,eventType,summary,location,recurringEventId," +
        "start(date,dateTime),end(date,dateTime),endTimeUnspecified," +
        "attendees(self,responseStatus)",
      {
        singleEvents: "true",
        maxResults: "2500",
        // With more than one guest, Google then gives only the person.
        maxAttendees: "1",
        timeMin: from.toISOString(),
        timeMax: to.toISOString(),
      },
    );
    return items.map((item) => storedEvent(item, calendarId)).filter((event) =>
      event !== null
    );
  }

  /** Whether a channel can send its notices to an address. The real Google asks for https. */
  admits(address: string): boolean {
    return !this.#isReal || address.startsWith("https://");
  }

  /** Opens a channel, by which Google says that the calendar changed. */
  async watch(
    token: string,
    googleId: string,
    o: { id: string; token: string; address: string },
  ): Promise<{ resourceId: string; expiresAt: Date }> {
    const { resourceId, expiration } = await this.#api(
      "watch",
      token,
      `${eventsPath(googleId)}/watch`,
      { id: o.id, token: o.token, type: "web_hook", address: o.address },
    );
    // Unix time in milliseconds, as a text or as a number.
    const expiresAt = new Date(Number(expiration ?? NaN));
    if (typeof resourceId !== "string" || isNaN(expiresAt.getTime())) {
      throw incomplete("watch");
    }
    return { resourceId, expiresAt };
  }

  /** Closes a channel. One that no longer exists is not an error. */
  async stop(
    token: string,
    channelId: string,
    resourceId: string,
  ): Promise<void> {
    try {
      await this.#api("stop", token, "channels/stop", {
        id: channelId,
        resourceId,
      });
    } catch (error) {
      if (!(error instanceof Refused && error.status === 404)) throw error;
    }
  }

  /** Takes the access back. One that no longer exists is not an error. */
  async revoke(refreshToken: string): Promise<void> {
    try {
      await this.#ask("revoke", `${this.#hosts.token}/revoke`, {
        method: "POST",
        body: new URLSearchParams({ token: refreshToken }),
      });
    } catch (error) {
      if (!(error instanceof Refused && error.reason === "invalid_token")) {
        throw error;
      }
    }
  }

  async #token(what: string, form: Record<string, string>): Promise<Body> {
    try {
      return await this.#ask(what, `${this.#hosts.token}/token`, {
        method: "POST",
        body: new URLSearchParams({
          client_id: this.#clientId,
          client_secret: this.#clientSecret,
          ...form,
        }),
      });
    } catch (error) {
      if (error instanceof Refused && error.reason === "invalid_grant") {
        throw new AccessLost(error.message);
      }
      throw error;
    }
  }

  /**
   * Every page of a list, with only those fields of its items, and without repeated
   * ids: an item can move between two pages.
   */
  async #list<Item extends { id: string }>(
    what: string,
    token: string,
    path: string,
    fields: string,
    query: Record<string, string>,
  ): Promise<Item[]> {
    const all = new Map<string, Item>();
    let next: Record<string, string> = {};
    while (true) {
      const page = await this.#api(
        what,
        token,
        `${path}?${new URLSearchParams({
          fields: `kind,nextPageToken,items(${fields})`,
          ...query,
          ...next,
        })}`,
      );
      // Google does not say whether an empty list comes when only some fields are
      // asked, so its kind tells it from an answer that is not a list. Taken for an
      // empty one, that would delete what is stored.
      const items = page.items ?? (typeof page.kind === "string" ? [] : null);
      if (!Array.isArray(items)) throw incomplete(what);
      for (const item of items as Item[]) {
        if (typeof item?.id !== "string") throw incomplete(what);
        all.set(item.id, item);
      }
      if (typeof page.nextPageToken !== "string") return [...all.values()];
      next = { pageToken: page.nextPageToken };
    }
  }

  /** Asks the Calendar API, with POST if there is something to send. */
  async #api(
    what: string,
    token: string,
    path: string,
    send?: Body,
  ): Promise<Body> {
    try {
      return await this.#ask(what, `${this.#hosts.api}/calendar/v3/${path}`, {
        method: send ? "POST" : "GET",
        headers: {
          authorization: `Bearer ${token}`,
          "content-type": "application/json",
        },
        body: send && JSON.stringify(send),
      });
    } catch (error) {
      if (!(error instanceof Refused)) throw error;
      // The token was just given, so it is not that it expired.
      if (error.status === 401) throw new AccessLost(error.message);
      if (error.reason === "pushNotSupportedForRequestedResource") {
        throw new NoPush(error.message);
      }
      throw error;
    }
  }

  async #ask(what: string, url: string, init: RequestInit): Promise<Body> {
    const fetch = this.#fetch;
    let response: Response;
    let text: string;
    try {
      response = await fetch(url, {
        ...init,
        signal: AbortSignal.timeout(timeLimit),
      });
      text = await response.text();
    } catch (error) {
      // Only its name: the message has the address, and with it that of the person.
      const name = error instanceof Error ? error.name : "unknown";
      throw new Error(`Google did not answer to ${what}: ${name}`);
    }
    const body = parsed(text);
    if (!response.ok) throw new Refused(what, response.status, reasonOf(body));
    return body;
  }
}

function eventsPath(googleId: string): string {
  return `calendars/${encodeURIComponent(googleId)}/events`;
}

function incomplete(what: string): Error {
  return new Error(`Google gave an incomplete answer to ${what}`);
}

/** The object of a JSON text, empty if it is none. The error of JSON.parse would show the text. */
function parsed(text: string): Body {
  try {
    const value = JSON.parse(text);
    return typeof value === "object" && value !== null ? value : {};
  } catch {
    return {};
  }
}

/** `{error: "<reason>"}` for the access, and `{error: {errors: [{reason}]}}` for the calendars. */
function reasonOf(body: Body): string {
  const error = body.error as
    | string
    | { errors?: { reason?: string }[] }
    | undefined;
  const reason = typeof error === "string" ? error : error?.errors?.[0]?.reason;
  return /^[A-Za-z_]+$/.test(reason ?? "") ? reason! : "unknown";
}

/** What an id token says. It comes straight from Google by TLS, so its signature is not checked. */
function payload(idToken: unknown): Body {
  try {
    return parsed(
      new TextDecoder().decode(fromBase64Url(String(idToken).split(".")[1])),
    );
  } catch {
    return {};
  }
}

/** The row of an event, or null if it is not one that the person attends. */
function storedEvent(
  event: GoogleEvent,
  calendarId: string,
): StoredEvent | null {
  const declined = event.attendees?.some((one) =>
    one.self && one.responseStatus === "declined"
  );
  if (
    event.status === "cancelled" || event.eventType === "workingLocation" ||
    declined
  ) return null;
  const time = event.start?.date ? days(event) : instants(event);
  return time && {
    id: `${calendarId}:${event.id}`,
    series_id: event.recurringEventId ?? null,
    name: shortText(event.summary),
    place: shortText(event.location),
    ...time,
  };
}

type Time = Pick<
  StoredEvent,
  "all_day" | "starts_at" | "ends_at" | "first_day" | "last_day"
>;

/** Of all day. Google's end is the day after the last one. */
function days(event: GoogleEvent): Time | null {
  const first = day(event.start?.date);
  if (!first) return null;
  const end = day(event.end?.date);
  const last = end && end > first
    ? new Date(end.getTime() - 24 * 60 * 60 * 1000)
    : first;
  return {
    all_day: 1,
    starts_at: null,
    ends_at: null,
    first_day: first.toISOString().slice(0, 10),
    last_day: last.toISOString().slice(0, 10),
  };
}

/** With hours. A wrong end leaves it without duration. */
function instants(event: GoogleEvent): Time | null {
  const start = instant(event.start?.dateTime);
  if (!start) return null;
  const end = event.endTimeUnspecified ? null : instant(event.end?.dateTime);
  return {
    all_day: 0,
    starts_at: start.toISOString(),
    ends_at: end && end >= start ? end.toISOString() : null,
    first_day: null,
    last_day: null,
  };
}

function day(text?: string): Date | null {
  const date = new Date(`${text}T00:00:00Z`);
  // Date takes February 30 for March 2.
  return !isNaN(date.getTime()) && date.toISOString().slice(0, 10) === text
    ? date
    : null;
}

function instant(text?: string): Date | null {
  // Without an offset, it would be read in the time zone of the server.
  if (!text || !/(Z|[+-]\d\d:\d\d)$/i.test(text)) return null;
  const date = new Date(text);
  const year = date.getUTCFullYear();
  // The others are written in a way that the database does not take.
  return year >= 1 && year <= 9999 ? date : null;
}

/** Cut to its limit, by whole characters, and without what Postgres does not take in a text. */
function shortText(text: unknown): string | null {
  if (typeof text !== "string") return null;
  const clean = text.replaceAll("\u0000", "").toWellFormed();
  return [...clean].slice(0, longestText).join("") || null;
}
