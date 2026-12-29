begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(9);

insert into auth.users (id, instance_id, aud, role, email)
values
  ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'b@example.com');

set local role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated"}', true);
select throws_ok($$select public.delete_account()$$, 'PT401', null, 'no session: PT401');

select set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-0000-0000-00000000000b","role":"authenticated"}', true);
select public.push_changes(4, $$ {"tasks": [{"id": "t", "updated_at": "2026-01-01T00:00:00Z", "name": "b", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}],
  "routines": [{"id": "r", "updated_at": "2026-01-01T00:00:00Z", "name": "b"}],
  "schedules": [{"id": "s", "updated_at": "2026-01-01T00:00:00Z", "weekdays": 1, "frequency": "{}"}],
  "routine_entries": [{"id": "e", "updated_at": "2026-01-01T00:00:00Z", "routine_id": "r", "task_id": "t", "position": 0}],
  "calendar_choices": [{"id": "c", "updated_at": "2026-01-01T00:00:00Z", "is_on": 1, "mode": "notification"}],
  "event_choices": [{"id": "v", "updated_at": "2026-01-01T00:00:00Z", "mode": null}]} $$::jsonb);
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select public.push_changes(4, $$ {"tasks": [{"id": "t", "updated_at": "2026-01-01T00:00:00Z", "name": "a", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}],
  "routines": [{"id": "r", "updated_at": "2026-01-01T00:00:00Z", "name": "a"}],
  "schedules": [{"id": "s", "updated_at": "2026-01-01T00:00:00Z", "weekdays": 1, "frequency": "{}"}],
  "routine_entries": [{"id": "e", "updated_at": "2026-01-01T00:00:00Z", "routine_id": "r", "task_id": "t", "position": 0}],
  "activations": [{"id": "x", "updated_at": "2026-01-01T00:00:00Z", "started_at": "2026-01-01T00:00:00Z"}],
  "calendar_choices": [{"id": "c", "updated_at": "2026-01-01T00:00:00Z", "is_on": 1, "mode": "notification"}],
  "event_choices": [{"id": "v", "updated_at": "2026-01-01T00:00:00Z", "mode": null}]} $$::jsonb);

-- What only the server writes.
reset role;
insert into public.calendar_accounts (user_id, id, updated_at, revision, email, state)
values ('bbbbbbbb-0000-0000-0000-00000000000b', 'g', now(), 1, 'b@example.com', 'connected');
insert into public.calendars (user_id, id, updated_at, revision, account_id, name, is_primary)
values ('bbbbbbbb-0000-0000-0000-00000000000b', 'c', now(), 1, 'g', 'b', 1);
insert into public.calendar_events (user_id, id, updated_at, revision, calendar_id, all_day, first_day, last_day)
values ('bbbbbbbb-0000-0000-0000-00000000000b', 'v', now(), 1, 'c', 1, '2026-01-01', '2026-01-01');
insert into public.calendar_accounts (user_id, id, updated_at, revision, email, state)
values ('aaaaaaaa-0000-0000-0000-00000000000a', 'g', now(), 1, 'a@example.com', 'connected');
insert into public.calendars (user_id, id, updated_at, revision, account_id, name, is_primary)
values ('aaaaaaaa-0000-0000-0000-00000000000a', 'c', now(), 1, 'g', 'a', 1);
insert into public.calendar_events (user_id, id, updated_at, revision, calendar_id, all_day, first_day, last_day)
values ('aaaaaaaa-0000-0000-0000-00000000000a', 'v', now(), 1, 'c', 1, '2026-01-01', '2026-01-01');
set local role authenticated;

select lives_ok($$select public.delete_account()$$, 'A deletes their account');

reset role;
select is((select count(*)::int from auth.users where id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'A is gone from auth.users');
select is(
  (select count(*)::int from public.accounts where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.tasks where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.routines where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.schedules where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.routine_entries where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.activations where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.calendar_accounts where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.calendars where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.calendar_events where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.calendar_choices where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.event_choices where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'),
  0, 'every row of A is gone');
select is((select count(*)::int from auth.users where id = 'bbbbbbbb-0000-0000-0000-00000000000b'), 1, 'B remains');
select is(
  (select count(*)::int from public.accounts where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.tasks where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.routines where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.schedules where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.routine_entries where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.calendar_accounts where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.calendars where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.calendar_events where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.calendar_choices where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.event_choices where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'),
  10, 'the rows of B remain');

-- The old session of A can no longer do anything.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select throws_ok($$select public.push_changes(4, '{}')$$, 'PT401', null, 'the old session cannot push');
select throws_ok($$select public.pull_changes(4, 0)$$, 'PT401', null, 'the old session cannot pull');
select throws_ok($$select public.delete_account()$$, 'PT401', null, 'the old session cannot delete again');

select * from finish();
rollback;
