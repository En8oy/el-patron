begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(53);

insert into auth.users (id, instance_id, aud, role, email)
values
  ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'b@example.com');

-- The lists of tables: a device pushes the choices, and pulls everything.
select is(private.pushed_tables(),
  array['tasks', 'schedules', 'routines', 'routine_entries', 'activations', 'calendar_choices', 'event_choices'],
  'the tables that a device may push');
select is(private.pulled_tables(),
  array['tasks', 'schedules', 'routines', 'routine_entries', 'activations',
    'calendar_accounts', 'calendars', 'calendar_events', 'calendar_choices', 'event_choices'],
  'the tables that a device pulls');
select ok(not has_function_privilege('anon', 'private.pushed_tables()', 'execute'), 'anon cannot execute pushed_tables');
select ok(not has_function_privilege('authenticated', 'private.pushed_tables()', 'execute'), 'authenticated cannot execute pushed_tables');
select ok(not has_function_privilege('anon', 'private.pulled_tables()', 'execute'), 'anon cannot execute pulled_tables');
select ok(not has_function_privilege('authenticated', 'private.push_rows(text, uuid, jsonb, bigint)', 'execute'), 'authenticated still cannot execute the row helper');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);

-- Nothing yet: the ten tables come, empty.
select is(public.pull_changes(5, 0) - 'now',
  '{"revision": 0, "more": false, "rows": {"tasks": [], "schedules": [], "routines": [], "routine_entries": [], "activations": [],
    "calendar_accounts": [], "calendars": [], "calendar_events": [], "calendar_choices": [], "event_choices": []}}'::jsonb,
  'an empty account pulls the ten tables');

-- An older app that only knows tasks.
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2026-01-01T10:00:00Z", "name": "one", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb),
  '{}'::jsonb, 'a push from version 4 with only tasks is stored');
select is((select revision from public.tasks where id = 't1'), 1::bigint, 'with the next revision');

-- A device pushes its choices and pulls them back.
select is(
  public.push_changes(5, $$ {
    "calendar_choices": [{"id": "c1", "updated_at": "2026-01-02T10:00:00Z", "deleted_at": null, "is_on": 1, "mode": "fullScreen", "warning_minutes": 15}],
    "event_choices": [{"id": "e1", "updated_at": "2026-01-02T10:00:00Z", "deleted_at": null, "mode": "onlySeen"},
                      {"id": "c1:series:s1", "updated_at": "2026-01-02T10:00:00Z", "deleted_at": null, "mode": null}]} $$::jsonb),
  '{}'::jsonb, 'the choices are stored and nothing comes back');
select is(public.pull_changes(5, 1) - 'now',
  '{"revision": 2, "more": false, "rows": {"tasks": [], "schedules": [], "routines": [], "routine_entries": [], "activations": [],
    "calendar_accounts": [], "calendars": [], "calendar_events": [],
    "calendar_choices": [{"id": "c1", "updated_at": "2026-01-02T10:00:00+00:00", "deleted_at": null, "is_on": 1, "mode": "fullScreen", "warning_minutes": 15}],
    "event_choices": [{"id": "c1:series:s1", "updated_at": "2026-01-02T10:00:00+00:00", "deleted_at": null, "mode": null},
                      {"id": "e1", "updated_at": "2026-01-02T10:00:00+00:00", "deleted_at": null, "mode": "onlySeen"}]}}'::jsonb,
  'both choices are pulled back, among the ten tables');

-- The rules of the other tables are those of the choices.
select is(
  public.push_changes(5, $$ {"calendar_choices": [{"id": "c1", "updated_at": "2026-01-01T10:00:00Z", "is_on": 0}]} $$::jsonb) #>> '{calendar_choices,0,is_on}',
  '1', 'an older choice loses and the stored one comes back');
select is(
  public.push_changes(5, $$ {"event_choices": [{"id": "e1", "updated_at": "2026-01-03T10:00:00Z", "mode": null}]} $$::jsonb),
  '{}'::jsonb, 'a newer choice wins');
select is((select mode from public.event_choices where id = 'e1'), null, 'an event goes back to alert as its calendar');

-- What only the server writes is refused, and nothing of the request is stored.
select throws_ok(
  format('select public.push_changes(5, %L)', jsonb_build_object(
    t, '[]'::jsonb,
    'event_choices', '[{"id": "refused", "updated_at": "2026-01-02T10:00:00Z"}]'::jsonb)),
  '22023', 'unknown table ' || t, 'pushing ' || t || ' is refused')
from unnest(array['calendar_accounts', 'calendars', 'calendar_events']) t;
select is((select count(*)::int from public.event_choices where id = 'refused'), 0, 'a refused request stores nothing');

-- Choices that do not exist.
select throws_ok(
  format('select public.push_changes(5, %L)', jsonb_build_object('calendar_choices', jsonb_build_array(
    '{"id": "bad", "updated_at": "2026-01-02T10:00:00Z", "is_on": 1, "mode": "notification"}'::jsonb || bad))),
  '23514', null, 'a calendar choice is refused with ' || bad::text)
from unnest(array['{"mode": "loud"}', '{"is_on": 2}', '{"warning_minutes": 7}', '{"warning_minutes": 0}']::jsonb[]) bad;
select throws_ok(
  $$select public.push_changes(5, '{"event_choices": [{"id": "bad", "updated_at": "2026-01-02T10:00:00Z", "mode": "loud"}]}')$$,
  '23514', null, 'an event choice with a wrong mode is refused');
select lives_ok(
  format('select public.push_changes(5, %L)', jsonb_build_object('calendar_choices', jsonb_build_array(jsonb_build_object(
    'id', 'm' || m, 'updated_at', '2026-01-02T10:00:00Z', 'is_on', 0, 'mode', 'onlySeen', 'warning_minutes', m)))),
  m || ' minutes before are accepted')
from unnest(array[5, 10, 15, 30, 60]) m;

-- B has none of it.
select set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-0000-0000-00000000000b","role":"authenticated"}', true);
select is(public.pull_changes(5, 0) #> '{rows,calendar_choices}', '[]'::jsonb, 'B does not pull the calendar choices of A');
select is(public.pull_changes(5, 0) #> '{rows,event_choices}', '[]'::jsonb, 'B does not pull the event choices of A');
select is(
  public.push_changes(5, $$ {"calendar_choices": [{"id": "c1", "updated_at": "2020-01-01T10:00:00Z", "is_on": 0, "mode": "onlySeen"}]} $$::jsonb),
  '{}'::jsonb, 'B stores a choice with an id that A has');
reset role;
select is((select mode from public.calendar_choices where id = 'c1' and user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 'fullScreen', 'the choice of A is untouched');

-- The checks of what the server writes.
create function pg_temp.event(p_id text, p_values jsonb) returns void language sql as $$
  insert into public.calendar_events
  select * from jsonb_populate_record(null::public.calendar_events, jsonb_build_object(
    'user_id', 'bbbbbbbb-0000-0000-0000-00000000000b', 'id', p_id, 'updated_at', now(), 'revision', 1, 'calendar_id', 'c1') || p_values)
$$;
select lives_ok($$select pg_temp.event('hours', '{"all_day": 0, "starts_at": "2026-01-01T10:00:00Z", "ends_at": "2026-01-01T11:00:00Z"}')$$, 'an event with hours');
select lives_ok($$select pg_temp.event('instant', '{"all_day": 0, "starts_at": "2026-01-01T10:00:00Z"}')$$, 'an event without duration');
select lives_ok($$select pg_temp.event('days', '{"all_day": 1, "first_day": "2026-01-01", "last_day": "2026-01-02"}')$$, 'an event of all day');
select throws_ok(format('select pg_temp.event(''bad'', %L)', bad), '23514', null, 'an event is refused with ' || bad)
from unnest(array[
  '{"all_day": 2, "starts_at": "2026-01-01T10:00:00Z"}',
  '{"all_day": 0}',
  '{"all_day": 0, "ends_at": "2026-01-01T10:00:00Z"}',
  '{"all_day": 0, "starts_at": "2026-01-01T10:00:00Z", "first_day": "2026-01-01"}',
  '{"all_day": 0, "starts_at": "2026-01-01T10:00:00Z", "last_day": "2026-01-01"}',
  '{"all_day": 1}',
  '{"all_day": 1, "first_day": "2026-01-01"}',
  '{"all_day": 1, "last_day": "2026-01-01"}',
  '{"all_day": 1, "first_day": "2026-01-01", "last_day": "2026-01-02", "starts_at": "2026-01-01T10:00:00Z"}',
  '{"all_day": 1, "first_day": "2026-01-01", "last_day": "2026-01-02", "ends_at": "2026-01-01T10:00:00Z"}',
  '{"all_day": 1, "first_day": "1/1/2026", "last_day": "2026-01-02"}',
  '{"all_day": 1, "first_day": "2026-01-01", "last_day": "2026-01-02T00:00:00Z"}']) bad;
select lives_ok(
  $$insert into public.calendar_accounts (user_id, id, updated_at, revision, email, state)
    values ('bbbbbbbb-0000-0000-0000-00000000000b', 'g', now(), 1, 'b@example.com', 'reconnect')$$,
  'an account can wait to be connected again');
select throws_ok(
  $$insert into public.calendar_accounts (user_id, id, updated_at, revision, email, state)
    values ('bbbbbbbb-0000-0000-0000-00000000000b', 'bad', now(), 1, 'b@example.com', 'lost')$$,
  '23514', null, 'a wrong state is refused');
select throws_ok(
  $$insert into public.calendars (user_id, id, updated_at, revision, account_id, name, is_primary)
    values ('bbbbbbbb-0000-0000-0000-00000000000b', 'bad', now(), 1, 'g', 'n', 2)$$,
  '23514', null, 'a primary that is not 0 or 1 is refused');

-- Pages: three revisions with 400 events each, and a calendar that only the last one has.
delete from public.calendar_choices;
delete from public.event_choices;
delete from public.tasks;
insert into public.calendar_events (user_id, id, updated_at, revision, calendar_id, all_day, starts_at)
select 'aaaaaaaa-0000-0000-0000-00000000000a', r || '-' || n, now(), r, 'c1', 0, now()
from generate_series(1, 3) r, generate_series(1, 400) n;
insert into public.calendars (user_id, id, updated_at, revision, account_id, name, is_primary)
values ('aaaaaaaa-0000-0000-0000-00000000000a', 'c1', now(), 4, 'g', 'n', 1);
update public.accounts set revision = 4 where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';

create temp table got (page int, id text) on commit drop;
grant all on got to authenticated;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
do $$
declare
  v_since bigint := 0;
  v_answer jsonb;
  v_page int := 0;
begin
  loop
    v_page := v_page + 1;
    v_answer := public.pull_changes(5, v_since);
    insert into got select v_page, r ->> 'id'
    from jsonb_array_elements((v_answer #> '{rows,calendar_events}') || (v_answer #> '{rows,calendars}')) r;
    v_since := (v_answer ->> 'revision')::bigint;
    exit when not (v_answer ->> 'more')::boolean or v_page > 10;
  end loop;
end $$;
select results_eq('select page, count(*)::int from got group by page order by page', 'values (1, 800), (2, 401)', 'the events come in pages of whole revisions');
select is((select count(distinct id)::int from got), 1201, 'and none is lost or repeated');
select is(public.pull_changes(5, 3) #>> '{rows,calendars,0,id}', 'c1', 'a revision with only a calendar is pulled');

reset role;
select * from finish();
rollback;
