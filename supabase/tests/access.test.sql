begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(51);

-- Two people. The tables are filled as the owner of the database, because
-- no client role can write to them.
insert into auth.users (id, instance_id, aud, role, email)
values
  ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'b@example.com');

insert into public.accounts (user_id, revision) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 2),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 2);

insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps)
select u, i, now(), r, 'n', 'normal', 'c', '[]', '[]'
from (values
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'same', 1),
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'only-a', 2),
  ('bbbbbbbb-0000-0000-0000-00000000000b'::uuid, 'same', 1)) as t(u, i, r);

insert into public.schedules (user_id, id, updated_at, revision, weekdays, frequency)
select u, i, now(), r, 1, '{}'
from (values
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'same', 1),
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'only-a', 2),
  ('bbbbbbbb-0000-0000-0000-00000000000b'::uuid, 'same', 1)) as t(u, i, r);

insert into public.routines (user_id, id, updated_at, revision, name)
select u, i, now(), r, 'n'
from (values
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'same', 1),
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'only-a', 2),
  ('bbbbbbbb-0000-0000-0000-00000000000b'::uuid, 'same', 1)) as t(u, i, r);

insert into public.routine_entries (user_id, id, updated_at, revision, routine_id, task_id, position)
select u, i, now(), r, 'x', 'y', 0
from (values
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'same', 1),
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'only-a', 2),
  ('bbbbbbbb-0000-0000-0000-00000000000b'::uuid, 'same', 1)) as t(u, i, r);

insert into public.activations (user_id, id, updated_at, revision, started_at)
select u, i, now(), r, now()
from (values
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'same', 1),
  ('aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'only-a', 2),
  ('bbbbbbbb-0000-0000-0000-00000000000b'::uuid, 'same', 1)) as t(u, i, r);

-- The same id exists for both people (inserted above without a clash).
select is((select count(*)::int from public.tasks where id = 'same'), 2,
  'the same id can exist for two accounts');

-- JSON columns are kept byte for byte and must be valid.
select throws_ok(
  $$insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps)
    values ('aaaaaaaa-0000-0000-0000-00000000000a', 'bad', now(), 9, 'n', 'normal', 'c', 'not json', '[]')$$,
  '23514', null, 'invalid JSON in messages is refused');
select throws_ok(
  $$insert into public.schedules (user_id, id, updated_at, revision, weekdays, frequency)
    values ('aaaaaaaa-0000-0000-0000-00000000000a', 'bad', now(), 9, 1, '{')$$,
  '23514', null, 'invalid JSON in frequency is refused');
select throws_ok(
  $$insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, goal, messages, steps)
    values ('aaaaaaaa-0000-0000-0000-00000000000a', 'bad', now(), 9, 'n', 'normal', 'c', '{', '[]', '[]')$$,
  '23514', null, 'invalid JSON in goal is refused');
select throws_ok(
  $$insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps)
    values ('aaaaaaaa-0000-0000-0000-00000000000a', 'bad', now(), 9, 'n', 'normal', 'c', '[]', '[')$$,
  '23514', null, 'invalid JSON in steps is refused');
select throws_ok(
  $$insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps, supervision)
    values ('aaaaaaaa-0000-0000-0000-00000000000a', 'bad', now(), 9, 'n', 'normal', 'c', '[]', '[]', 'x')$$,
  '23514', null, 'invalid JSON in supervision is refused');
select lives_ok(
  $$insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps)
    values ('aaaaaaaa-0000-0000-0000-00000000000a', 'spaced', now(), 9, 'n', 'normal', 'c', '[ 1,  2 ]', '[]')$$,
  'valid JSON is accepted');
select is((select messages from public.tasks where id = 'spaced'), '[ 1,  2 ]',
  'JSON text comes back byte for byte');
delete from public.tasks where id = 'spaced';

-- Person A.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);

select is((select count(*)::int from public.accounts), 1, 'A reads one account row');
select is((select user_id::text from public.accounts), 'aaaaaaaa-0000-0000-0000-00000000000a', 'A reads their account');
select is((select count(*)::int from public.tasks), 2, 'A reads only their tasks');
select is((select count(*)::int from public.schedules), 2, 'A reads only their schedules');
select is((select count(*)::int from public.routines), 2, 'A reads only their routines');
select is((select count(*)::int from public.routine_entries), 2, 'A reads only their routine entries');
select is((select count(*)::int from public.activations), 2, 'A reads only their activations');

select throws_ok($$insert into public.accounts (user_id) values ('aaaaaaaa-0000-0000-0000-00000000000a')$$, '42501', null, 'A cannot insert accounts');
select throws_ok($$update public.accounts set revision = 99$$, '42501', null, 'A cannot update accounts');
select throws_ok($$delete from public.accounts$$, '42501', null, 'A cannot delete accounts');

select throws_ok($$insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'n', now(), 1, 'n', 'normal', 'c', '[]', '[]')$$, '42501', null, 'A cannot insert tasks');
select throws_ok($$update public.tasks set name = 'x'$$, '42501', null, 'A cannot update tasks');
select throws_ok($$delete from public.tasks$$, '42501', null, 'A cannot delete tasks');

select throws_ok($$insert into public.schedules (user_id, id, updated_at, revision, weekdays, frequency) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'n', now(), 1, 1, '{}')$$, '42501', null, 'A cannot insert schedules');
select throws_ok($$update public.schedules set weekdays = 2$$, '42501', null, 'A cannot update schedules');
select throws_ok($$delete from public.schedules$$, '42501', null, 'A cannot delete schedules');

select throws_ok($$insert into public.routines (user_id, id, updated_at, revision, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'n', now(), 1, 'n')$$, '42501', null, 'A cannot insert routines');
select throws_ok($$update public.routines set name = 'x'$$, '42501', null, 'A cannot update routines');
select throws_ok($$delete from public.routines$$, '42501', null, 'A cannot delete routines');

select throws_ok($$insert into public.routine_entries (user_id, id, updated_at, revision, routine_id, task_id, position) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'n', now(), 1, 'x', 'y', 0)$$, '42501', null, 'A cannot insert routine entries');
select throws_ok($$update public.routine_entries set position = 3$$, '42501', null, 'A cannot update routine entries');
select throws_ok($$delete from public.routine_entries$$, '42501', null, 'A cannot delete routine entries');

select throws_ok($$insert into public.activations (user_id, id, updated_at, revision, started_at) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'n', now(), 1, now())$$, '42501', null, 'A cannot insert activations');
select throws_ok($$update public.activations set until = 'x'$$, '42501', null, 'A cannot update activations');
select throws_ok($$delete from public.activations$$, '42501', null, 'A cannot delete activations');

-- Person B sees the other side.
select set_config('request.jwt.claims',
  '{"sub":"bbbbbbbb-0000-0000-0000-00000000000b","role":"authenticated"}', true);
select is((select count(*)::int from public.tasks), 1, 'B reads only their tasks');
select is((select count(*)::int from public.tasks where id = 'only-a'), 0, 'B does not see the rows of A');
select is((select count(*)::int from public.activations), 1, 'B reads only their activations');
select throws_ok($$delete from public.tasks$$, '42501', null, 'B cannot delete tasks either');

-- Anonymous callers read nothing.
reset role;
set local role anon;
select throws_ok($$select * from public.accounts$$, '42501', null, 'anon cannot read accounts');
select throws_ok($$select * from public.tasks$$, '42501', null, 'anon cannot read tasks');
select throws_ok($$select * from public.schedules$$, '42501', null, 'anon cannot read schedules');
select throws_ok($$select * from public.routines$$, '42501', null, 'anon cannot read routines');
select throws_ok($$select * from public.routine_entries$$, '42501', null, 'anon cannot read routine entries');
select throws_ok($$select * from public.activations$$, '42501', null, 'anon cannot read activations');
select throws_ok($$insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'n', now(), 1, 'n', 'normal', 'c', '[]', '[]')$$, '42501', null, 'anon cannot insert tasks');

-- Deleting A from auth.users removes all of A and none of B.
reset role;
delete from auth.users where id = 'aaaaaaaa-0000-0000-0000-00000000000a';

select is((select count(*)::int from public.accounts where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'accounts of A are gone');
select is((select count(*)::int from public.tasks where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'tasks of A are gone');
select is((select count(*)::int from public.schedules where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'schedules of A are gone');
select is((select count(*)::int from public.routines where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'routines of A are gone');
select is((select count(*)::int from public.routine_entries where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'routine entries of A are gone');
select is((select count(*)::int from public.activations where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 0, 'activations of A are gone');
select is(
  (select count(*)::int from public.accounts where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.tasks where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.schedules where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.routines where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.routine_entries where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
  + (select count(*)::int from public.activations where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'),
  6, 'all the rows of B remain');

select * from finish();
rollback;
