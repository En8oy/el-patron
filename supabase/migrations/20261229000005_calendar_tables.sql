-- The Google calendars in the sync: five tables, and the functions of the sync
-- with them. The accounts, the calendars and the events are only written by the
-- server; the choices of a person are pushed by their devices, as tasks are.
-- What the server deletes stays as a row, for the devices to delete it too, but it
-- is emptied: an account has no email, a calendar no name, and an event no name or
-- place. The email and the name of a calendar are then ''.

create table public.calendar_accounts (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  email text not null,
  state text not null check (state in ('connected', 'reconnect')),
  primary key (user_id, id)
);
create index calendar_accounts_user_id_revision_idx on public.calendar_accounts (user_id, revision);

-- silent_since: since when there is no news of the calendar, or null.
create table public.calendars (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  account_id text not null,
  name text not null,
  is_primary integer not null check (is_primary in (0, 1)),
  silent_since timestamptz,
  primary key (user_id, id)
);
create index calendars_user_id_revision_idx on public.calendars (user_id, revision);

-- One row for each date of an event. With hours it has instants, and without
-- ends_at it has no duration. Of all day it has days, yyyy-mm-dd, both included.
-- An event without a name, if it is not deleted, is one whose details Google does not show.
create table public.calendar_events (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  calendar_id text not null,
  series_id text,
  name text,
  place text,
  all_day integer not null check (all_day in (0, 1)),
  starts_at timestamptz,
  ends_at timestamptz,
  first_day text check (first_day ~ '^\d{4}-\d{2}-\d{2}$'),
  last_day text check (last_day ~ '^\d{4}-\d{2}-\d{2}$'),
  primary key (user_id, id),
  constraint calendar_events_hours_or_days check (
    case when all_day = 1
      then first_day is not null and last_day is not null and starts_at is null and ends_at is null
      else starts_at is not null and first_day is null and last_day is null
    end)
);
create index calendar_events_user_id_revision_idx on public.calendar_events (user_id, revision);

-- The id is the one of the calendar.
create table public.calendar_choices (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  is_on integer not null check (is_on in (0, 1)),
  mode text not null check (mode in ('onlySeen', 'notification', 'fullScreen')),
  warning_minutes integer check (warning_minutes in (5, 10, 15, 30, 60)),
  primary key (user_id, id)
);
create index calendar_choices_user_id_revision_idx on public.calendar_choices (user_id, revision);

-- The id is the one of the event, or '<calendar id>:series:<series id>'.
-- Without a mode it alerts as its calendar: a choice is emptied, never deleted.
create table public.event_choices (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  mode text check (mode in ('onlySeen', 'notification', 'fullScreen')),
  primary key (user_id, id)
);
create index event_choices_user_id_revision_idx on public.event_choices (user_id, revision);

alter table public.calendar_accounts enable row level security;
alter table public.calendars enable row level security;
alter table public.calendar_events enable row level security;
alter table public.calendar_choices enable row level security;
alter table public.event_choices enable row level security;

revoke all on public.calendar_accounts from anon, authenticated;
grant select on public.calendar_accounts to authenticated;
revoke all on public.calendars from anon, authenticated;
grant select on public.calendars to authenticated;
revoke all on public.calendar_events from anon, authenticated;
grant select on public.calendar_events to authenticated;
revoke all on public.calendar_choices from anon, authenticated;
grant select on public.calendar_choices to authenticated;
revoke all on public.event_choices from anon, authenticated;
grant select on public.event_choices to authenticated;

create policy "calendar_accounts: owner reads" on public.calendar_accounts
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "calendars: owner reads" on public.calendars
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "calendar_events: owner reads" on public.calendar_events
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "calendar_choices: owner reads" on public.calendar_choices
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "event_choices: owner reads" on public.event_choices
  for select to authenticated
  using (user_id = (select auth.uid()));

-- The tables that a device may push, in the order in which they are stored.
create function private.pushed_tables()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['tasks', 'schedules', 'routines', 'routine_entries', 'activations',
    'calendar_choices', 'event_choices'];
$$;
revoke execute on function private.pushed_tables() from public, anon, authenticated;

-- The tables that a device pulls. pull_changes runs as the person, so they need
-- to execute this one.
create function private.pulled_tables()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['tasks', 'schedules', 'routines', 'routine_entries', 'activations',
    'calendar_accounts', 'calendars', 'calendar_events', 'calendar_choices', 'event_choices'];
$$;
revoke execute on function private.pulled_tables() from public, anon;
grant execute on function private.pulled_tables() to authenticated;

-- As in 20261221000002, with the list of tables in one place.
create or replace function private.push_rows(
  p_table text, p_user uuid, p_rows jsonb, p_revision bigint,
  out stored int, out sent_back jsonb)
language plpgsql
security definer
set search_path = ''
set timezone = 'UTC'
as $$
declare
  v_now timestamptz := now();
  v_change jsonb;
  v_current jsonb;
  v_merged jsonb;
  v_sent jsonb;
  v_final jsonb;
  v_updated timestamptz;
  v_deleted timestamptz;
  v_store boolean;
begin
  if p_table <> all (private.pushed_tables()) then
    raise exception 'unknown table %', p_table using errcode = '22023';
  end if;
  if jsonb_typeof(p_rows) is distinct from 'array' then
    raise exception 'the rows of % must be a list', p_table using errcode = '22023';
  end if;

  stored := 0;
  sent_back := '[]'::jsonb;

  for v_change in select value from jsonb_array_elements(p_rows) loop
    if jsonb_typeof(v_change) is distinct from 'object' then
      raise exception 'each row of % must be an object', p_table using errcode = '22023';
    end if;
    -- The owner and the revision are the server's, never the request's.
    v_change := v_change - 'user_id' - 'revision';
    if v_change ->> 'id' is null then
      raise exception 'each row of % needs an id', p_table using errcode = '22023';
    end if;

    execute format('select to_jsonb(t) from public.%I t where t.user_id = $1 and t.id = $2', p_table)
      into v_current using p_user, v_change ->> 'id';

    -- Note: new rows are populated from a null record, so a later column that is
    -- not null and has a default would not get it from a request of an older app.
    -- What the request says, as the table would read it. Keys that are no
    -- column are dropped, and keys that are not mentioned stay as stored.
    execute format('select to_jsonb(r) from jsonb_populate_record(null::public.%I, $1) r', p_table)
      into v_sent using v_change;
    execute format('select to_jsonb(r) from jsonb_populate_record(null::public.%I, $1) r', p_table)
      into v_merged using coalesce(v_current, '{}'::jsonb) || v_change || jsonb_build_object('user_id', p_user);

    -- A time later than now is now, before comparing. (least() skips nulls.)
    v_updated := (v_merged ->> 'updated_at')::timestamptz;
    v_deleted := (v_merged ->> 'deleted_at')::timestamptz;
    if v_updated > v_now then v_updated := v_now; end if;
    if v_deleted > v_now then v_deleted := v_now; end if;
    v_merged := v_merged || jsonb_build_object('updated_at', v_updated, 'deleted_at', v_deleted);

    if v_current is null then
      v_store := true;
    elsif v_current ->> 'deleted_at' is not null then
      v_store := false;
    elsif v_deleted is not null then
      -- A deletion wins whatever its time.
      v_store := true;
      v_merged := v_merged || jsonb_build_object(
        'updated_at', greatest(v_updated, (v_current ->> 'updated_at')::timestamptz));
    else
      v_store := v_updated > (v_current ->> 'updated_at')::timestamptz;
    end if;

    if v_store then
      v_merged := v_merged || jsonb_build_object('revision', p_revision);
      execute format('delete from public.%I where user_id = $1 and id = $2', p_table)
        using p_user, v_change ->> 'id';
      execute format('insert into public.%1$I select * from jsonb_populate_record(null::public.%1$I, $1)', p_table)
        using v_merged;
      stored := stored + 1;
      v_final := v_merged;
    else
      v_final := v_current;
    end if;

    -- The row goes back if any key that the request mentions is not as sent.
    if exists (
      select 1 from jsonb_object_keys(v_change) k
      where v_final ? k and v_final -> k is distinct from v_sent -> k
    ) then
      sent_back := sent_back || (v_final - 'user_id' - 'revision');
    end if;
  end loop;
end;
$$;
revoke execute on function private.push_rows(text, uuid, jsonb, bigint) from public, anon, authenticated;

-- As in 20261222000003, with the list of tables in one place.
create or replace function public.push_changes(p_version int, p_changes jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
set timezone = 'UTC'
as $$
declare
  v_user uuid := private.check_session(p_version);
  v_revision bigint;
  v_table text;
  v_pushed record;
  v_total int := 0;
  v_back jsonb := '{}'::jsonb;
begin
  if jsonb_typeof(p_changes) is distinct from 'object' then
    raise exception 'the changes must be an object' using errcode = '22023';
  end if;
  for v_table in select jsonb_object_keys(p_changes) loop
    if v_table <> all (private.pushed_tables()) then
      raise exception 'unknown table %', v_table using errcode = '22023';
    end if;
  end loop;
  perform private.check_write_limits(p_changes);

  -- One request at a time for each account, from here until the commit.
  insert into public.accounts (user_id) values (v_user) on conflict do nothing;
  select revision + 1 into v_revision from public.accounts where user_id = v_user for update;

  for v_table in select unnest(private.pushed_tables()) loop
    if p_changes ? v_table then
      select * into v_pushed from private.push_rows(v_table, v_user, p_changes -> v_table, v_revision);
      v_total := v_total + v_pushed.stored;
      if jsonb_array_length(v_pushed.sent_back) > 0 then
        v_back := v_back || jsonb_build_object(v_table, v_pushed.sent_back);
      end if;
    end if;
  end loop;

  -- The revision moves only when something was stored.
  if v_total > 0 then
    update public.accounts set revision = v_revision where user_id = v_user;
  end if;
  return v_back;
end;
$$;
revoke execute on function public.push_changes(int, jsonb) from public, anon;
grant execute on function public.push_changes(int, jsonb) to authenticated;

-- As in 20261221000002, with the tables of the calendars and the list in one place.
create or replace function public.pull_changes(p_version int, p_since bigint)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
set timezone = 'UTC'
as $$
declare
  v_user uuid := private.check_session(p_version);
  v_now timestamptz := now();
  v_last bigint;
  v_more boolean;
  v_rows jsonb := '{}'::jsonb;
  v_new text;
  v_table text;
  v_list jsonb;
begin
  if p_since is null or p_since < 0 then
    raise exception 'p_since must be 0 or more' using errcode = '22023';
  end if;

  -- Whole revisions, in order, until there are at least 500 rows.
  select string_agg(format('select revision from public.%I where user_id = $1 and revision > $2', t), ' union all ')
    into v_new from unnest(private.pulled_tables()) t;
  execute format(
    'select coalesce(min(revision) filter (where running >= 500), max(revision))
       from (
         select revision, sum(n) over (order by revision) as running
         from (select revision, count(*) as n from (%s) all_rows group by revision) per_revision
       ) cumulative', v_new)
    into v_last using v_user, p_since;

  -- With nothing new, every table comes with an empty list.
  if v_last is null then
    select jsonb_object_agg(t, '[]'::jsonb) into v_rows from unnest(private.pulled_tables()) t;
    return jsonb_build_object('revision', p_since, 'more', false, 'now', v_now, 'rows', v_rows);
  end if;

  for v_table in select unnest(private.pulled_tables()) loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(t) - ''user_id'' - ''revision'' order by t.revision, t.id), ''[]''::jsonb)
         from public.%I t where t.user_id = $1 and t.revision > $2 and t.revision <= $3', v_table)
      into v_list using v_user, p_since, v_last;
    v_rows := v_rows || jsonb_build_object(v_table, v_list);
  end loop;

  execute format('select exists (%s)', v_new) into v_more using v_user, v_last;

  return jsonb_build_object('revision', v_last, 'more', v_more, 'now', v_now, 'rows', v_rows);
end;
$$;
revoke execute on function public.pull_changes(int, bigint) from public, anon;
grant execute on function public.pull_changes(int, bigint) to authenticated;
