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
  "routine_entries": [{"id": "e", "updated_at": "2026-01-01T00:00:00Z", "routine_id": "r", "task_id": "t", "position": 0}]} $$::jsonb);
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select public.push_changes(4, $$ {"tasks": [{"id": "t", "updated_at": "2026-01-01T00:00:00Z", "name": "a", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}],
  "routines": [{"id": "r", "updated_at": "2026-01-01T00:00:00Z", "name": "a"}],
  "schedules": [{"id": "s", "updated_at": "2026-01-01T00:00:00Z", "weekdays": 1, "frequency": "{}"}],
  "routine_entries": [{"id": "e", "updated_at": "2026-01-01T00:00:00Z", "routine_id": "r", "task_id": "t", "position": 0}],
  "activations": [{"id": "x", "updated_at": "2026-01-01T00:00:00Z", "started_at": "2026-01-01T00:00:00Z"}]} $$::jsonb);

select lives_ok($$select public.delete_account()$$, 'A deletes their account');

reset role;
select is((select count(*)::int from auth.users where id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'A is gone from auth.users');
select is(
  (select count(*)::int from public.accounts where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.tasks where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.routines where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.schedules where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.routine_entries where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a')
  + (select count(*)::int from public.activations where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'),
  0, 'every row of A is gone');
select is((select count(*)::int from auth.users where id = 'bbbbbbbb-0000-0000-0000-00000000000b'), 1, 'B remains');
select is(
  (select count(*)::int from public.accounts where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.tasks where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.routines where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.schedules where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.routine_entries where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'),
  5, 'the rows of B remain');

-- The old session of A can no longer do anything.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select throws_ok($$select public.push_changes(4, '{}')$$, 'PT401', null, 'the old session cannot push');
select throws_ok($$select public.pull_changes(4, 0)$$, 'PT401', null, 'the old session cannot pull');
select throws_ok($$select public.delete_account()$$, 'PT401', null, 'the old session cannot delete again');

select * from finish();
rollback;
