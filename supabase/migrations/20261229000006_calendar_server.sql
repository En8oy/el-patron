-- What only the server touches of the Google calendars: the access to Google, the
-- readings and what is left to undo there. The function of the calendars, which
-- is the only one that talks to Google, calls the functions of public with the
-- service role; no person can execute them, nor read these tables.
--
-- Locks: what writes a synced table locks the row of public.accounts first, and
-- then the rest, as push_changes and delete_account do, so they cannot deadlock.
-- What does not lock the account never waits for a second row.

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;
create extension if not exists supabase_vault with schema vault;

-- The states of connecting: each is used once, and lives 10 minutes.
create table private.calendar_logins (
  state_hash text primary key,
  user_id uuid not null references auth.users on delete cascade,
  verifier text not null,
  return_to text not null,
  created_at timestamptz not null default now()
);
create index calendar_logins_user_id_idx on private.calendar_logins (user_id);

-- The access to Google of each connected account, already encrypted.
create table private.calendar_access (
  user_id uuid not null references auth.users on delete cascade,
  account_id text not null,
  google_id text not null,
  access text not null,
  -- When its list of calendars was read, or null.
  listed_at timestamptz,
  primary key (user_id, account_id)
);
create index calendar_access_google_id_idx on private.calendar_access (google_id);

-- The reading of each calendar of a connected account, on or off, and its channel.
-- They go with their access and not with the person, so that the channels can
-- still be read when the access is deleted, whatever deletes it.
create table private.calendar_watches (
  user_id uuid not null,
  calendar_id text not null,
  account_id text not null,
  google_id text not null,
  -- When to read it, or null while it is off.
  due_at timestamptz,
  -- The reading that runs, and until when nobody else starts one.
  claim uuid,
  claimed_until timestamptz,
  -- Whether a notice came after that reading started.
  noticed boolean not null default false,
  failures integer not null default 0,
  -- The last good reading or, before the first, when it was turned on.
  read_at timestamptz not null default now(),
  channel_id text unique,
  token_hash text,
  resource_id text,
  channel_expires_at timestamptz,
  primary key (user_id, calendar_id),
  foreign key (user_id, account_id) references private.calendar_access on delete cascade
);
create index calendar_watches_account_idx on private.calendar_watches (user_id, account_id);
create index calendar_watches_due_at_idx on private.calendar_watches (due_at);

-- What is left to undo in Google: channels to stop and, with a google_id, an
-- access to revoke. It outlives the person, so it does not have their id here, only
-- that of their Google account, to not revoke it while someone has it connected.
-- It goes when it is undone or after 7 days.
create table private.calendar_undos (
  id uuid primary key default gen_random_uuid(),
  access text not null,
  google_id text,
  channels jsonb not null default '[]',
  created_at timestamptz not null default now(),
  tried_at timestamptz
);

revoke all on private.calendar_logins, private.calendar_access, private.calendar_watches, private.calendar_undos
  from public, anon, authenticated, service_role;

-- Locks the account of a person, creating it if missing, and returns its next
-- revision, which the caller writes if it changed something. Null if the person
-- is gone.
create function private.lock_account(p_user uuid)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_revision bigint;
begin
  select revision + 1 into v_revision from public.accounts where user_id = p_user for update;
  if v_revision is null then
    insert into public.accounts (user_id) select id from auth.users where id = p_user on conflict do nothing;
    select revision + 1 into v_revision from public.accounts where user_id = p_user for update;
  end if;
  return v_revision;
end;
$$;

-- Asks the function of the calendars to do what is due. The address and the key
-- are in the Vault; without them, as in a local database, it does nothing. It is only
-- a hint, as the task calls every 5 minutes, so a failure does not stop what the
-- caller was doing. The warning leaves out the message, which can have the key.
create function private.call_calendar()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_key text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'calendar_url';
  select decrypted_secret into v_key from vault.decrypted_secrets where name = 'calendar_key';
  if v_url is null or v_key is null then
    return;
  end if;
  perform net.http_post(
    url := v_url,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-calendar-key', v_key));
exception when others then
  raise warning 'the function of the calendars could not be called: %', sqlstate;
end;
$$;

-- Stops reading a calendar: its events are deleted and emptied with that revision,
-- and its channel is left to stop. The calendar keeps its name, to be turned on again.
-- The caller has locked the account. Returns how many synced rows changed.
create function private.turn_off_calendar(p_user uuid, p_calendar_id text, p_revision bigint)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_events int;
  v_calendars int;
begin
  insert into private.calendar_undos (access, channels)
  select a.access, jsonb_build_array(jsonb_build_object('channel_id', w.channel_id, 'resource_id', w.resource_id))
  from private.calendar_watches w
  join private.calendar_access a on a.user_id = w.user_id and a.account_id = w.account_id
  where w.user_id = p_user and w.calendar_id = p_calendar_id and w.channel_id is not null;

  update private.calendar_watches
  set due_at = null, claim = null, claimed_until = null, noticed = false, failures = 0,
    channel_id = null, token_hash = null, resource_id = null, channel_expires_at = null
  where user_id = p_user and calendar_id = p_calendar_id;

  update public.calendar_events
  set deleted_at = now(), updated_at = now(), revision = p_revision, name = null, place = null
  where user_id = p_user and calendar_id = p_calendar_id and deleted_at is null;
  get diagnostics v_events = row_count;
  update public.calendars set silent_since = null, updated_at = now(), revision = p_revision
  where user_id = p_user and id = p_calendar_id and silent_since is not null and deleted_at is null;
  get diagnostics v_calendars = row_count;
  return v_events + v_calendars;
end;
$$;

-- Ends a reading that failed, or never ended, and counts it. The next one waits 1,
-- 2, 4... up to 30 minutes from p_since, which also moves the calendar behind those
-- that were due before; a notice that came during the reading makes it due at once.
-- After 2 hours without a good reading, the calendar says since when there is no news.
-- It does nothing if the claim is not the current one.
create function private.count_failure(p_user uuid, p_calendar_id text, p_claim uuid, p_since timestamptz)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_revision bigint := private.lock_account(p_user);
  v_read_at timestamptz;
begin
  update private.calendar_watches
  set claim = null, claimed_until = null, noticed = false, failures = failures + 1,
    due_at = case when noticed then now()
      else p_since + least(30, 2 ^ least(failures, 5)) * interval '1 minute' end
  where user_id = p_user and calendar_id = p_calendar_id and claim = p_claim
  returning read_at into v_read_at;
  if v_read_at <= now() - interval '2 hours' then
    update public.calendars set silent_since = v_read_at, updated_at = now(), revision = v_revision
    where user_id = p_user and id = p_calendar_id and silent_since is distinct from v_read_at;
    if found then
      update public.accounts set revision = v_revision where user_id = p_user;
    end if;
  end if;
end;
$$;

-- A choice turns its calendar on or off. push_rows deletes and inserts what it
-- stores, so whether it was on is in calendar_watches: with a due_at it was.
-- The choice was stored under the lock of the account, with the revision that is
-- written at the end, so what is deleted here takes that one too.
-- Several choices of a transaction call once: the request leaves when it ends, and
-- then finds them all. The mark that it called ends with the transaction too.
create function private.calendar_choice_stored()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.is_on = 1 and new.deleted_at is null then
    update private.calendar_watches set due_at = now(), read_at = now()
    where user_id = new.user_id and calendar_id = new.id and due_at is null;
    if found and current_setting('calendar.called', true) is distinct from 'yes' then
      perform set_config('calendar.called', 'yes', true);
      perform private.call_calendar();
    end if;
  else
    perform private.turn_off_calendar(new.user_id, new.id, new.revision);
  end if;
  return null;
end;
$$;
create trigger calendar_choice_stored after insert on public.calendar_choices
  for each row execute function private.calendar_choice_stored();

-- An access that is deleted, by disconnecting or with the person, is left to
-- revoke, and its channels to stop.
create function private.calendar_access_deleted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into private.calendar_undos (access, google_id, channels)
  select old.access, old.google_id, coalesce(
    jsonb_agg(jsonb_build_object('channel_id', channel_id, 'resource_id', resource_id) order by channel_id), '[]')
  from private.calendar_watches
  where user_id = old.user_id and account_id = old.account_id and channel_id is not null;
  return old;
end;
$$;
create trigger calendar_access_deleted before delete on private.calendar_access
  for each row execute function private.calendar_access_deleted();

-- Removes what expired: logins, undos of 7 days, what pg_cron wrote of our tasks more
-- than 7 days ago, and events that ended more than 30 days ago. Those take no
-- revision, as each device removes its own. An account that is locked is left for the
-- next time, so this never waits.
create function private.clean_calendar()
returns void
language plpgsql
security definer
set search_path = ''
set timezone = 'UTC'
as $$
declare
  v_time timestamptz := now() - interval '30 days';
  v_day text := to_char(now() - interval '30 days', 'YYYY-MM-DD');
  v_user uuid;
begin
  delete from private.calendar_logins where created_at <= now() - interval '10 minutes';
  delete from private.calendar_undos where created_at <= now() - interval '7 days';
  -- By number, as a run that did not start has no times.
  delete from cron.job_run_details
  where jobid in (select jobid from cron.job where jobname in ('calendar', 'calendar-clean'))
    and runid <= (select max(runid) from cron.job_run_details where start_time <= now() - interval '7 days');
  for v_user in
    select a.user_id from public.accounts a
    where exists (select 1 from public.calendar_events e
      where e.user_id = a.user_id and (coalesce(e.ends_at, e.starts_at) < v_time or e.last_day < v_day))
    for update skip locked
  loop
    delete from public.calendar_events e
    where e.user_id = v_user and (coalesce(e.ends_at, e.starts_at) < v_time or e.last_day < v_day);
  end loop;
end;
$$;

create function public.calendar_begin(p_user uuid, p_state_hash text, p_verifier text, p_return_to text)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.calendar_logins (state_hash, user_id, verifier, return_to)
  values (p_state_hash, p_user, p_verifier, p_return_to);
$$;

-- Where to return with a state, or null if it is unknown or expired. It is not spent.
create function public.calendar_return_to(p_state_hash text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select return_to from private.calendar_logins
  where state_hash = p_state_hash and created_at > now() - interval '10 minutes';
$$;

-- The verifier of a state, once and only for its person; null otherwise.
create function public.calendar_take_login(p_user uuid, p_state_hash text)
returns text
language sql
security definer
set search_path = ''
as $$
  delete from private.calendar_logins
  where state_hash = p_state_hash and user_id = p_user and created_at > now() - interval '10 minutes'
  returning verifier;
$$;

-- Keeps the access to a Google account, new or connected again. Raises PT401 if
-- the person is gone, so that the access is not taken for stored.
create function public.calendar_connected(p_user uuid, p_account_id text, p_google_id text, p_email text, p_access text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_revision bigint := private.lock_account(p_user);
begin
  if v_revision is null then
    raise exception 'unknown_person' using errcode = 'PT401';
  end if;

  -- An access that is replaced is not left to revoke: Google would revoke the new one with it.
  insert into private.calendar_access (user_id, account_id, google_id, access)
  values (p_user, p_account_id, p_google_id, p_access)
  on conflict (user_id, account_id) do update
    set google_id = excluded.google_id, access = excluded.access, listed_at = null;
  update private.calendar_watches set due_at = now(), claim = null, claimed_until = null, failures = 0
  where user_id = p_user and account_id = p_account_id and due_at is not null;

  insert into public.calendar_accounts as a (user_id, id, updated_at, revision, email, state)
  values (p_user, p_account_id, now(), v_revision, p_email, 'connected')
  on conflict (user_id, id) do update
    set updated_at = excluded.updated_at, deleted_at = null, revision = excluded.revision,
      email = excluded.email, state = excluded.state
    where (a.deleted_at, a.email, a.state) is distinct from (null::timestamptz, excluded.email, excluded.state);
  if found then
    update public.accounts set revision = v_revision where user_id = p_user;
  end if;
end;
$$;

-- Stores the whole list of calendars of an account: [{id, google_id, name, is_primary}].
create function public.calendar_store_list(p_user uuid, p_account_id text, p_calendars jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_revision bigint;
  v_changed int := 0;
  v_count int;
  v_missing text;
begin
  if jsonb_typeof(p_calendars) is distinct from 'array' then
    raise exception 'the calendars must be a list' using errcode = '22023';
  end if;
  v_revision := private.lock_account(p_user);
  -- Nothing is written if the account was disconnected meanwhile.
  update private.calendar_access set listed_at = now() where user_id = p_user and account_id = p_account_id;
  if not found then
    return;
  end if;

  insert into public.calendars as c (user_id, id, updated_at, revision, account_id, name, is_primary)
  select p_user, l.id, now(), v_revision, p_account_id, l.name, l.is_primary
  from jsonb_to_recordset(p_calendars) as l (id text, name text, is_primary int)
  on conflict (user_id, id) do update
    set updated_at = excluded.updated_at, deleted_at = null, revision = excluded.revision,
      account_id = excluded.account_id, name = excluded.name, is_primary = excluded.is_primary, silent_since = case
        when c.deleted_at is null then c.silent_since end
    where (c.deleted_at, c.account_id, c.name, c.is_primary)
      is distinct from (null::timestamptz, excluded.account_id, excluded.name, excluded.is_primary);
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;

  -- One that was already chosen is on from the start.
  insert into private.calendar_watches (user_id, calendar_id, account_id, google_id, due_at)
  select p_user, l.id, p_account_id, l.google_id, (
    select now() from public.calendar_choices h
    where h.user_id = p_user and h.id = l.id and h.is_on = 1 and h.deleted_at is null)
  from jsonb_to_recordset(p_calendars) as l (id text, google_id text)
  on conflict (user_id, calendar_id) do update
    set account_id = excluded.account_id, google_id = excluded.google_id;

  insert into public.calendar_choices (user_id, id, updated_at, revision, is_on, mode)
  select p_user, l.id, now(), v_revision, 1, 'notification'
  from jsonb_to_recordset(p_calendars) as l (id text, is_primary int)
  where l.is_primary = 1
  on conflict (user_id, id) do nothing;
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;

  for v_missing in
    select w.calendar_id from private.calendar_watches w
    where w.user_id = p_user and w.account_id = p_account_id
      and w.calendar_id not in (select l.id from jsonb_to_recordset(p_calendars) as l (id text))
  loop
    v_changed := v_changed + private.turn_off_calendar(p_user, v_missing, v_revision);
    delete from private.calendar_watches where user_id = p_user and calendar_id = v_missing;
    update public.calendars set deleted_at = now(), updated_at = now(), revision = v_revision, name = ''
    where user_id = p_user and id = v_missing and deleted_at is null;
    get diagnostics v_count = row_count;
    v_changed := v_changed + v_count;
  end loop;

  if v_changed > 0 then
    update public.accounts set revision = v_revision where user_id = p_user;
  end if;
end;
$$;

-- The connected accounts whose list was not read in the last day.
create function public.calendar_accounts_to_list(p_limit int)
returns table (user_id uuid, account_id text, access text)
language sql
stable
security definer
set search_path = ''
as $$
  select x.user_id, x.account_id, x.access
  from private.calendar_access x
  join public.calendar_accounts a on a.user_id = x.user_id and a.id = x.account_id
  where a.state = 'connected' and a.deleted_at is null
    and (x.listed_at is null or x.listed_at < now() - interval '1 day')
  order by x.listed_at nulls first
  limit p_limit;
$$;

-- Takes calendars to read, for 3 minutes. One whose earlier reading never ended
-- counts it as a failure first, waiting from when that reading started, so it is only
-- taken again now if that wait is over. That needs the lock of its account; the
-- accounts go in order, so that two claims cannot wait for each other. Then it only locks
-- rows that nobody holds. If a calendar is turned off or disconnected meanwhile, its
-- row does not match any more when it is locked: its due_at is null, or it is gone.
create function public.calendar_claim(p_limit int, p_user uuid default null)
returns table (user_id uuid, calendar_id text, account_id text, google_id text, access text, claim uuid,
  channel_id text, resource_id text, channel_expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_lost record;
begin
  for v_lost in
    select l.user_id, l.calendar_id, l.claim, l.claimed_until - interval '3 minutes' as started_at from (
      select w.user_id, w.calendar_id, w.claim, w.claimed_until
      from private.calendar_watches w
      join public.calendar_accounts a on a.user_id = w.user_id and a.id = w.account_id
      where w.due_at <= now() and w.claimed_until <= now()
        and a.state = 'connected' and a.deleted_at is null
        and (p_user is null or w.user_id = p_user)
      order by w.due_at
      limit p_limit
    ) l
    order by l.user_id, l.calendar_id
  loop
    perform private.count_failure(v_lost.user_id, v_lost.calendar_id, v_lost.claim, v_lost.started_at);
  end loop;

  return query
  with due as (
    select w.user_id, w.calendar_id, x.access
    from private.calendar_watches w
    join private.calendar_access x on x.user_id = w.user_id and x.account_id = w.account_id
    join public.calendar_accounts a on a.user_id = w.user_id and a.id = w.account_id
    where w.due_at <= now() and w.claim is null
      and a.state = 'connected' and a.deleted_at is null
      and (p_user is null or w.user_id = p_user)
    order by w.due_at
    limit p_limit
    for update of w skip locked
  )
  update private.calendar_watches w
  set claim = gen_random_uuid(), claimed_until = now() + interval '3 minutes', noticed = false
  from due
  where w.user_id = due.user_id and w.calendar_id = due.calendar_id
  returning w.user_id, w.calendar_id, w.account_id, w.google_id, due.access, w.claim,
    w.channel_id, w.resource_id, w.channel_expires_at;
end;
$$;

-- Stores the whole window of a calendar: [{id, series_id, name, place, all_day,
-- starts_at, ends_at, first_day, last_day}]. Only what is different is written, and
-- what is missing is deleted and emptied, unless it ended more than 2 days ago: it only left the
-- window, and stays until it is cleaned. The days are of the zone of the person,
-- which is not known here, so those have a day of margin. False, writing nothing, if the claim is not the
-- current one: turning off, disconnecting and losing the access take it away.
create function public.calendar_store_events(p_user uuid, p_calendar_id text, p_claim uuid, p_events jsonb)
returns boolean
language plpgsql
security definer
set search_path = ''
set timezone = 'UTC'
as $$
declare
  v_revision bigint;
  v_changed int := 0;
  v_count int;
  v_time timestamptz := now() - interval '2 days';
  v_day text := to_char(now() - interval '1 day', 'YYYY-MM-DD');
begin
  if jsonb_typeof(p_events) is distinct from 'array' then
    raise exception 'the events must be a list' using errcode = '22023';
  end if;
  v_revision := private.lock_account(p_user);
  -- A notice that came during the reading leaves it due at once.
  update private.calendar_watches
  set claim = null, claimed_until = null, noticed = false, failures = 0, read_at = now(),
    due_at = case when noticed then now() else now() + interval '30 minutes' end
  where user_id = p_user and calendar_id = p_calendar_id and claim = p_claim;
  if not found then
    return false;
  end if;

  insert into public.calendar_events as e (user_id, id, updated_at, revision, calendar_id,
    series_id, name, place, all_day, starts_at, ends_at, first_day, last_day)
  select p_user, s.id, now(), v_revision, p_calendar_id,
    s.series_id, s.name, s.place, s.all_day, s.starts_at, s.ends_at, s.first_day, s.last_day
  from jsonb_populate_recordset(null::public.calendar_events, p_events) s
  on conflict (user_id, id) do update
    set updated_at = excluded.updated_at, deleted_at = null, revision = excluded.revision,
      calendar_id = excluded.calendar_id, series_id = excluded.series_id, name = excluded.name,
      place = excluded.place, all_day = excluded.all_day, starts_at = excluded.starts_at,
      ends_at = excluded.ends_at, first_day = excluded.first_day, last_day = excluded.last_day
    where (e.deleted_at, e.calendar_id, e.series_id, e.name, e.place, e.all_day,
        e.starts_at, e.ends_at, e.first_day, e.last_day)
      is distinct from (null::timestamptz, excluded.calendar_id, excluded.series_id, excluded.name, excluded.place, excluded.all_day,
        excluded.starts_at, excluded.ends_at, excluded.first_day, excluded.last_day);
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;

  update public.calendar_events e
  set deleted_at = now(), updated_at = now(), revision = v_revision, name = null, place = null
  where e.user_id = p_user and e.calendar_id = p_calendar_id and e.deleted_at is null
    and (coalesce(e.ends_at, e.starts_at) >= v_time or e.last_day >= v_day)
    and e.id not in (select s ->> 'id' from jsonb_array_elements(p_events) s);
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;

  update public.calendars set silent_since = null, updated_at = now(), revision = v_revision
  where user_id = p_user and id = p_calendar_id and silent_since is not null;
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;

  if v_changed > 0 then
    update public.accounts set revision = v_revision where user_id = p_user;
  end if;
  return true;
end;
$$;

-- A reading failed: it is tried again later, by the rule of count_failure.
create function public.calendar_failed(p_user uuid, p_calendar_id text, p_claim uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  select private.count_failure(p_user, p_calendar_id, p_claim, now());
$$;

-- Google does not accept that access any more: the person has to connect again. If
-- they already did, the stored access is another, and nothing changes.
create function public.calendar_access_lost(p_user uuid, p_account_id text, p_access text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_revision bigint := private.lock_account(p_user);
begin
  perform 1 from private.calendar_access
  where user_id = p_user and account_id = p_account_id and access = p_access;
  if not found then
    return;
  end if;
  update private.calendar_watches set claim = null, claimed_until = null
  where user_id = p_user and account_id = p_account_id;
  update public.calendar_accounts set state = 'reconnect', updated_at = now(), revision = v_revision
  where user_id = p_user and id = p_account_id and state <> 'reconnect' and deleted_at is null;
  if found then
    update public.accounts set revision = v_revision where user_id = p_user;
  end if;
end;
$$;

-- Keeps the new channel of a calendar, and leaves the one it replaces to stop.
-- False if there is nothing to keep it for, because the calendar was turned off, left
-- the list or was disconnected meanwhile: then the caller stops it.
create function public.calendar_channel(p_user uuid, p_calendar_id text, p_channel_id text, p_token_hash text,
  p_resource_id text, p_expires_at timestamptz)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.lock_account(p_user);
  insert into private.calendar_undos (access, channels)
  select a.access, jsonb_build_array(jsonb_build_object('channel_id', w.channel_id, 'resource_id', w.resource_id))
  from private.calendar_watches w
  join private.calendar_access a on a.user_id = w.user_id and a.account_id = w.account_id
  where w.user_id = p_user and w.calendar_id = p_calendar_id and w.due_at is not null
    and w.channel_id is not null and w.channel_id is distinct from p_channel_id;

  update private.calendar_watches
  set channel_id = p_channel_id, token_hash = p_token_hash, resource_id = p_resource_id, channel_expires_at = p_expires_at
  where user_id = p_user and calendar_id = p_calendar_id and due_at is not null;
  return found;
end;
$$;

-- Google says that a calendar changed. False for a channel that is not known.
create function public.calendar_noticed(p_channel_id text, p_token_hash text, p_resource_id text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  update private.calendar_watches set due_at = now(), noticed = true
  where channel_id = p_channel_id and token_hash = p_token_hash and resource_id = p_resource_id;
  return found;
end;
$$;

-- Deletes an account of Google with its calendars and events, and what they said: only
-- their emptied rows stay. The choices stay too, for when it is connected again.
create function public.calendar_disconnect(p_user uuid, p_account_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_revision bigint := private.lock_account(p_user);
  v_changed int := 0;
  v_count int;
begin
  -- Its trigger leaves what is to undo, and the watches go with it.
  delete from private.calendar_access where user_id = p_user and account_id = p_account_id;

  update public.calendar_events e
  set deleted_at = now(), updated_at = now(), revision = v_revision, name = null, place = null
  from public.calendars c
  where c.user_id = p_user and c.account_id = p_account_id
    and e.user_id = p_user and e.calendar_id = c.id and e.deleted_at is null;
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;
  update public.calendars set deleted_at = now(), updated_at = now(), revision = v_revision, name = ''
  where user_id = p_user and account_id = p_account_id and deleted_at is null;
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;
  update public.calendar_accounts set deleted_at = now(), updated_at = now(), revision = v_revision, email = ''
  where user_id = p_user and id = p_account_id and deleted_at is null;
  get diagnostics v_count = row_count;
  v_changed := v_changed + v_count;

  if v_changed > 0 then
    update public.accounts set revision = v_revision where user_id = p_user;
  end if;
end;
$$;

-- What is left to undo, first what was not tried yet. Whether to revoke is decided
-- now and not when it was listed: revoking takes the access from everyone who has
-- the same Google account, and someone may have connected it since.
create function public.calendar_to_undo(p_limit int)
returns table (id uuid, access text, channels jsonb, revoke boolean)
language sql
security definer
set search_path = ''
as $$
  with next as (
    select n.id from private.calendar_undos n
    order by n.tried_at nulls first, n.created_at
    limit p_limit
    for update skip locked
  )
  update private.calendar_undos u set tried_at = now()
  from next
  where u.id = next.id
  returning u.id, u.access, u.channels, u.google_id is not null
    and not exists (select 1 from private.calendar_access a where a.google_id = u.google_id);
$$;

create function public.calendar_undone(p_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from private.calendar_undos where id = p_id;
$$;

revoke execute on function private.lock_account(uuid) from public, anon, authenticated;
revoke execute on function private.call_calendar() from public, anon, authenticated;
revoke execute on function private.turn_off_calendar(uuid, text, bigint) from public, anon, authenticated;
revoke execute on function private.count_failure(uuid, text, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function private.calendar_choice_stored() from public, anon, authenticated;
revoke execute on function private.calendar_access_deleted() from public, anon, authenticated;
revoke execute on function private.clean_calendar() from public, anon, authenticated;

revoke execute on function public.calendar_begin(uuid, text, text, text) from public, anon, authenticated;
revoke execute on function public.calendar_return_to(text) from public, anon, authenticated;
revoke execute on function public.calendar_take_login(uuid, text) from public, anon, authenticated;
revoke execute on function public.calendar_connected(uuid, text, text, text, text) from public, anon, authenticated;
revoke execute on function public.calendar_store_list(uuid, text, jsonb) from public, anon, authenticated;
revoke execute on function public.calendar_accounts_to_list(int) from public, anon, authenticated;
revoke execute on function public.calendar_claim(int, uuid) from public, anon, authenticated;
revoke execute on function public.calendar_store_events(uuid, text, uuid, jsonb) from public, anon, authenticated;
revoke execute on function public.calendar_failed(uuid, text, uuid) from public, anon, authenticated;
revoke execute on function public.calendar_access_lost(uuid, text, text) from public, anon, authenticated;
revoke execute on function public.calendar_channel(uuid, text, text, text, text, timestamptz) from public, anon, authenticated;
revoke execute on function public.calendar_noticed(text, text, text) from public, anon, authenticated;
revoke execute on function public.calendar_disconnect(uuid, text) from public, anon, authenticated;
revoke execute on function public.calendar_to_undo(int) from public, anon, authenticated;
revoke execute on function public.calendar_undone(uuid) from public, anon, authenticated;
grant execute on function public.calendar_begin(uuid, text, text, text) to service_role;
grant execute on function public.calendar_return_to(text) to service_role;
grant execute on function public.calendar_take_login(uuid, text) to service_role;
grant execute on function public.calendar_connected(uuid, text, text, text, text) to service_role;
grant execute on function public.calendar_store_list(uuid, text, jsonb) to service_role;
grant execute on function public.calendar_accounts_to_list(int) to service_role;
grant execute on function public.calendar_claim(int, uuid) to service_role;
grant execute on function public.calendar_store_events(uuid, text, uuid, jsonb) to service_role;
grant execute on function public.calendar_failed(uuid, text, uuid) to service_role;
grant execute on function public.calendar_access_lost(uuid, text, text) to service_role;
grant execute on function public.calendar_channel(uuid, text, text, text, text, timestamptz) to service_role;
grant execute on function public.calendar_noticed(text, text, text) to service_role;
grant execute on function public.calendar_disconnect(uuid, text) to service_role;
grant execute on function public.calendar_to_undo(int) to service_role;
grant execute on function public.calendar_undone(uuid) to service_role;

-- Apart, so that a cleaning that fails does not undo the call.
select cron.schedule('calendar', '*/5 * * * *', 'select private.call_calendar()');
select cron.schedule('calendar-clean', '*/5 * * * *', 'select private.clean_calendar()');
