-- The server side of the sync: the functions that store the changes of a
-- device, hand out what is new, and delete an account. The tables are only
-- written here; each person reads their own rows through the policies.

-- The app listens to the row of the account to know that the revision moved.
-- The synced tables are not published: a device downloads them with pull_changes.
-- Only inserts and updates are broadcast: the deletion of an account is not news.
alter publication supabase_realtime add table public.accounts;
alter publication supabase_realtime set (publish = 'insert, update');

-- Helpers live in a schema that the API does not expose.
create schema private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

-- The person of the session. Raises PT401 (no session, or the person is gone)
-- and PT426 (the app understands a version of the data that is too old).
-- PostgREST answers PTnnn errors with the HTTP status nnn.
create function private.check_session(p_version int)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'not_signed_in' using errcode = 'PT401';
  end if;
  if not exists (select 1 from auth.users where id = v_user) then
    raise exception 'unknown_person' using errcode = 'PT401';
  end if;
  if p_version is null or p_version < 4 then
    raise exception 'app_too_old' using errcode = 'PT426';
  end if;
  return v_user;
end;
$$;
revoke execute on function private.check_session(int) from public, anon;
grant execute on function private.check_session(int) to authenticated;

-- Applies the rows of one table for one person, under the lock of the account.
-- Returns how many rows were stored, and the stored version of each row whose
-- stored version is not the one that was sent.
create function private.push_rows(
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
  if p_table <> all (array['tasks', 'schedules', 'routines', 'routine_entries', 'activations']) then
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

create function public.push_changes(p_version int, p_changes jsonb)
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
    if v_table <> all (array['tasks', 'schedules', 'routines', 'routine_entries', 'activations']) then
      raise exception 'unknown table %', v_table using errcode = '22023';
    end if;
  end loop;

  -- One request at a time for each account, from here until the commit.
  insert into public.accounts (user_id) values (v_user) on conflict do nothing;
  select revision + 1 into v_revision from public.accounts where user_id = v_user for update;

  for v_table in select unnest(array['tasks', 'schedules', 'routines', 'routine_entries', 'activations']) loop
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

create function public.pull_changes(p_version int, p_since bigint)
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
  v_table text;
  v_list jsonb;
begin
  if p_since is null or p_since < 0 then
    raise exception 'p_since must be 0 or more' using errcode = '22023';
  end if;

  -- Whole revisions, in order, until there are at least 500 rows.
  select coalesce(min(revision) filter (where running >= 500), max(revision)) into v_last
  from (
    select revision, sum(n) over (order by revision) as running
    from (
      select revision, count(*) as n from (
        select revision from public.tasks where user_id = v_user and revision > p_since
        union all select revision from public.schedules where user_id = v_user and revision > p_since
        union all select revision from public.routines where user_id = v_user and revision > p_since
        union all select revision from public.routine_entries where user_id = v_user and revision > p_since
        union all select revision from public.activations where user_id = v_user and revision > p_since
      ) all_rows
      group by revision
    ) per_revision
  ) cumulative;

  if v_last is null then
    return jsonb_build_object('revision', p_since, 'more', false, 'now', v_now, 'rows', jsonb_build_object(
      'tasks', '[]'::jsonb, 'schedules', '[]'::jsonb, 'routines', '[]'::jsonb,
      'routine_entries', '[]'::jsonb, 'activations', '[]'::jsonb));
  end if;

  for v_table in select unnest(array['tasks', 'schedules', 'routines', 'routine_entries', 'activations']) loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(t) - ''user_id'' - ''revision'' order by t.revision, t.id), ''[]''::jsonb)
         from public.%I t where t.user_id = $1 and t.revision > $2 and t.revision <= $3', v_table)
      into v_list using v_user, p_since, v_last;
    v_rows := v_rows || jsonb_build_object(v_table, v_list);
  end loop;

  select exists (
    select 1 from public.tasks where user_id = v_user and revision > v_last
    union all select 1 from public.schedules where user_id = v_user and revision > v_last
    union all select 1 from public.routines where user_id = v_user and revision > v_last
    union all select 1 from public.routine_entries where user_id = v_user and revision > v_last
    union all select 1 from public.activations where user_id = v_user and revision > v_last
  ) into v_more;

  return jsonb_build_object('revision', v_last, 'more', v_more, 'now', v_now, 'rows', v_rows);
end;
$$;
revoke execute on function public.pull_changes(int, bigint) from public, anon;
grant execute on function public.pull_changes(int, bigint) to authenticated;

create function public.delete_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'not_signed_in' using errcode = 'PT401';
  end if;
  -- Same order as push_changes: the account row first, so they cannot deadlock.
  perform 1 from public.accounts where user_id = v_user for update;
  -- The rows of every table go with the person (on delete cascade).
  delete from auth.users where id = v_user;
  if not found then
    raise exception 'unknown_person' using errcode = 'PT401';
  end if;
end;
$$;
revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
