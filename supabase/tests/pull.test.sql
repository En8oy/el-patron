begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(29);

insert into auth.users (id, instance_id, aud, role, email)
values
  ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'b@example.com');

set local role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated"}', true);
select throws_ok($$select public.pull_changes(4, 0)$$, 'PT401', null, 'no session: PT401');
select set_config('request.jwt.claims', '{"sub":"cccccccc-0000-0000-0000-00000000000c","role":"authenticated"}', true);
select throws_ok($$select public.pull_changes(4, 0)$$, 'PT401', null, 'a person that no longer exists: PT401');
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select throws_ok($$select public.pull_changes(3, 0)$$, 'PT426', 'app_too_old', 'version 3: PT426');
select throws_ok($$select public.pull_changes(4, null)$$, '22023', null, 'no starting point: 22023');
select throws_ok($$select public.pull_changes(4, -1)$$, '22023', null, 'a negative starting point: 22023');

-- Nothing yet.
select is(public.pull_changes(4, 0) - 'now',
  '{"revision": 0, "more": false, "rows": {"tasks": [], "schedules": [], "routines": [], "routine_entries": [], "activations": [],
    "calendar_accounts": [], "calendars": [], "calendar_events": [], "calendar_choices": [], "event_choices": []}}'::jsonb,
  'an empty account pulls nothing and keeps the revision');
select is((public.pull_changes(4, 0) ->> 'now')::timestamptz, now(), 'the empty answer carries the time of the server');
select ok((public.pull_changes(4, 0) ->> 'now') like '%+00:00', 'in UTC with an explicit zone');
select is((public.pull_changes(4, 7)) -> 'revision', '7'::jsonb, 'with nothing new the revision is the one asked for');

-- B writes, A must not see it.
select set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-0000-0000-00000000000b","role":"authenticated"}', true);
select public.push_changes(4, '{"routines": [{"id": "of-b", "updated_at": "2026-01-01T00:00:00Z", "name": "B"}]}');
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select is(jsonb_array_length(public.pull_changes(4, 0) #> '{rows,routines}'), 0, 'A does not pull the rows of B');

-- The shape of a row.
select public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2026-01-01T10:00:00.5Z", "name": "one", "type": "normal", "closing": "c",
  "messages": "[ 1 ]", "steps": "[]", "supervision": "{\"a\": 1}", "alert": "fullScreen"}]} $$::jsonb);
select is(public.pull_changes(4, 0) #> '{rows,tasks,0}',
  '{"id": "t1", "updated_at": "2026-01-01T10:00:00.5+00:00", "deleted_at": null, "name": "one", "type": "normal", "closing": "c",
    "goal": null, "messages": "[ 1 ]", "steps": "[]", "usual_schedule_id": null, "supervision": "{\"a\": 1}", "alert": "fullScreen"}'::jsonb,
  'a row comes without user_id and revision, with an explicit zone');
select is(public.pull_changes(4, 0) -> 'revision', '1'::jsonb, 'the revision is the last one included');
select is((public.pull_changes(4, 0) ->> 'now')::timestamptz, now(), 'an answer with rows carries the time of the server');
select is(public.pull_changes(4, 0) -> 'more', 'false'::jsonb, 'nothing is left');
select is(public.pull_changes(4, 1) - 'now', '{"revision": 1, "more": false, "rows": {"tasks": [], "schedules": [], "routines": [], "routine_entries": [], "activations": [],
    "calendar_accounts": [], "calendars": [], "calendar_events": [], "calendar_choices": [], "event_choices": []}}'::jsonb,
  'asking after the last revision returns nothing');

-- The zone of the session does not change the text.
set local timezone to 'America/Mexico_City';
select is(public.pull_changes(4, 0) #>> '{rows,tasks,0,updated_at}', '2026-01-01T10:00:00.5+00:00', 'times are in UTC whatever the zone of the session');
reset timezone;

-- Deleted rows are pulled too, and each revision comes in order.
select public.push_changes(4, $$ {"tasks": [{"id": "t2", "updated_at": "2026-01-02T10:00:00Z", "deleted_at": "2026-01-02T10:00:00Z", "name": "two", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb);
select is(public.pull_changes(4, 1) #>> '{rows,tasks,0,id}', 't2', 'a deleted row is pulled');
select is(public.pull_changes(4, 1) -> 'revision', '2'::jsonb, 'after revision 1 comes revision 2');
select is(jsonb_array_length(public.pull_changes(4, 0) #> '{rows,tasks}'), 2, 'from the start both come');
select is(public.pull_changes(4, 0) #>> '{rows,tasks,1,id}', 't2', 'in revision order');

-- Whole revisions, at least 500 rows.
reset role;
delete from public.tasks where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
update public.accounts set revision = 0 where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);

create temp table rows600 on commit drop as
select jsonb_build_object('tasks', jsonb_agg(jsonb_build_object('id', 'big-' || n, 'updated_at', '2026-05-01T00:00:00Z',
  'name', 'n', 'type', 'normal', 'closing', 'c', 'messages', '[]', 'steps', '[]'))) as changes
from generate_series(1, 600) n;
grant select on rows600 to authenticated;

select is(public.push_changes(4, (select changes from rows600)), '{}'::jsonb, '600 rows are stored in one push');
select is(jsonb_array_length(public.pull_changes(4, 0) #> '{rows,tasks}'), 600, '600 rows of one revision come in one pull');
select is(public.pull_changes(4, 0) -> 'more', 'false'::jsonb, 'and nothing is left');

reset role;
delete from public.tasks where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
update public.accounts set revision = 0 where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);

select public.push_changes(4, (select jsonb_build_object('tasks', jsonb_agg(jsonb_build_object('id', 'p' || p || '-' || n, 'updated_at', '2026-05-01T00:00:00Z',
  'name', 'n', 'type', 'normal', 'closing', 'c', 'messages', '[]', 'steps', '[]'))) from generate_series(1, 300) n, (values (1)) v(p)));
select public.push_changes(4, (select jsonb_build_object('tasks', jsonb_agg(jsonb_build_object('id', 'p' || p || '-' || n, 'updated_at', '2026-05-01T00:00:00Z',
  'name', 'n', 'type', 'normal', 'closing', 'c', 'messages', '[]', 'steps', '[]'))) from generate_series(1, 300) n, (values (2)) v(p)));
select public.push_changes(4, (select jsonb_build_object('tasks', jsonb_agg(jsonb_build_object('id', 'p' || p || '-' || n, 'updated_at', '2026-05-01T00:00:00Z',
  'name', 'n', 'type', 'normal', 'closing', 'c', 'messages', '[]', 'steps', '[]'))) from generate_series(1, 300) n, (values (3)) v(p)));

select is(jsonb_array_length(public.pull_changes(4, 0) #> '{rows,tasks}'), 600, 'three revisions of 300: the first pull stops after 600 rows');
select is(public.pull_changes(4, 0) -> 'revision', '2'::jsonb, 'it ends at whole revision 2');
select is(public.pull_changes(4, 0) -> 'more', 'true'::jsonb, 'and says there is more');

create temp table got (id text) on commit drop;
grant all on got to authenticated;
do $$
declare
  v_since bigint := 0;
  v_page jsonb;
  v_pages int := 0;
begin
  loop
    v_page := public.pull_changes(4, v_since);
    insert into got select r ->> 'id' from jsonb_array_elements(v_page #> '{rows,tasks}') r;
    v_since := (v_page ->> 'revision')::bigint;
    v_pages := v_pages + 1;
    exit when not (v_page ->> 'more')::boolean or v_pages > 10;
  end loop;
end $$;
select is((select count(*)::int from got), 900, 'a loop gets all 900 rows');
select is((select count(distinct id)::int from got), 900, 'each exactly once');

-- Microseconds survive.
select public.push_changes(4, $$ {"tasks": [{"id": "micro", "updated_at": "2026-01-01T10:00:00.123456Z", "name": "m", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb);
select is(public.pull_changes(4, 3) #>> '{rows,tasks,0,updated_at}', '2026-01-01T10:00:00.123456+00:00', 'microseconds survive');

select * from finish();
rollback;
