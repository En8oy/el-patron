-- Limits on what one request to push_changes may write, so that a signed-in
-- person cannot fill the database, or hold the lock of their account, with a
-- single huge request. A request over a limit is refused whole with 22023, like
-- any other malformed request; the app never sends one.
--
-- The limits, and why (the app keeps them in app/lib/data/sync_store.dart):
--
-- * At most 5000 rows in one request. The app sends whole saves, oldest first,
--   until a request has at least 500 rows, so a request has 500 rows plus the
--   last save. The largest save is a routine imported at the limits of the
--   routine format (200 tasks, each with its usual schedule, the routine, and
--   200 entries with their own schedules): about 1000 rows. Two saves that
--   touch the same rows travel as one, which can make a save larger, so the
--   limit leaves five times that. The app splits a save only if it alone is
--   over the limit.
--
-- * At most 1 MiB (1048576 bytes in UTF-8) in one field, text or JSON. The
--   largest fields are the steps and messages of a task, kept as JSON text: the
--   routine format allows 50 texts of 1000 characters, about 200 KB even if
--   every character took 4 bytes, and a typed task with a hundred long steps is
--   a few tens of KB. Names are a few hundred bytes. A row with a larger field
--   stays on the device, waiting, and is never sent.
--
-- Realtime: supabase_realtime publishes only inserts and updates, and the
-- setting is for every table of the publication (see 20261221000002). A later
-- table whose deletions must be broadcast needs a publication of its own.

create function private.check_write_limits(p_changes jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_rows int;
begin
  -- What is not a list or an object is refused later, with its own message.
  select coalesce(sum(jsonb_array_length(t.value)), 0) into v_rows
  from jsonb_each(p_changes) t
  where jsonb_typeof(t.value) = 'array';
  if v_rows > 5000 then
    raise exception 'too many rows in one request: % (at most 5000)', v_rows using errcode = '22023';
  end if;

  if exists (
    select 1
    from jsonb_each(p_changes) t,
      jsonb_array_elements(case when jsonb_typeof(t.value) = 'array' then t.value else '[]'::jsonb end) r,
      jsonb_each(case when jsonb_typeof(r.value) = 'object' then r.value else '{}'::jsonb end) f
    where octet_length(case when jsonb_typeof(f.value) = 'string' then f.value #>> '{}' else f.value::text end) > 1048576
  ) then
    raise exception 'a field is larger than 1 MiB' using errcode = '22023';
  end if;
end;
$$;
revoke execute on function private.check_write_limits(jsonb) from public, anon, authenticated;

-- As in 20261221000002, with the limits checked before taking the lock.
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
    if v_table <> all (array['tasks', 'schedules', 'routines', 'routine_entries', 'activations']) then
      raise exception 'unknown table %', v_table using errcode = '22023';
    end if;
  end loop;
  perform private.check_write_limits(p_changes);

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
