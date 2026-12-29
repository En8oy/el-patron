begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(79);

insert into auth.users (id, instance_id, aud, role, email)
values
  ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'b@example.com');

-- B already has a task and a routine whose ids A will use too.
insert into public.accounts (user_id, revision) values ('bbbbbbbb-0000-0000-0000-00000000000b', 5);
insert into public.tasks (user_id, id, updated_at, revision, name, type, closing, messages, steps)
values ('bbbbbbbb-0000-0000-0000-00000000000b', 'shared', now() - interval '1 day', 5, 'of B', 'normal', 'c', '[]', '[]');

-- The functions are for signed-in people only.
select ok(not has_function_privilege('anon', 'public.push_changes(int, jsonb)', 'execute'), 'anon cannot execute push_changes');
select ok(not has_function_privilege('anon', 'public.pull_changes(int, bigint)', 'execute'), 'anon cannot execute pull_changes');
select ok(not has_function_privilege('anon', 'public.delete_account()', 'execute'), 'anon cannot execute delete_account');
select ok(has_function_privilege('authenticated', 'public.push_changes(int, jsonb)', 'execute'), 'authenticated can execute push_changes');
select ok(has_function_privilege('authenticated', 'public.pull_changes(int, bigint)', 'execute'), 'authenticated can execute pull_changes');
select ok(has_function_privilege('authenticated', 'public.delete_account()', 'execute'), 'authenticated can execute delete_account');
select ok(not has_function_privilege('anon', 'private.check_session(int)', 'execute'), 'anon cannot execute the session helper');
select ok(not has_function_privilege('authenticated', 'private.push_rows(text, uuid, jsonb, bigint)', 'execute'), 'authenticated cannot execute the row helper');
select ok(not has_function_privilege('anon', 'private.push_rows(text, uuid, jsonb, bigint)', 'execute'), 'anon cannot execute the row helper');
select ok(not has_schema_privilege('anon', 'private', 'usage'), 'anon cannot use the private schema');

-- The app listens to the account row, never to the synced tables.
select ok(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'accounts'), 'accounts is published to realtime');
select is((select pubinsert and pubupdate and not pubdelete and not pubtruncate from pg_publication where pubname = 'supabase_realtime'), true, 'realtime broadcasts inserts and updates only');
select is((select count(*)::int from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename in ('tasks', 'schedules', 'routines', 'routine_entries', 'activations', 'calendar_accounts', 'calendars', 'calendar_events', 'calendar_choices', 'event_choices')), 0, 'the synced tables are not published to realtime');

set local role anon;
select throws_ok($$select public.push_changes(4, '{}')$$, '42501', null, 'anon is refused by push_changes');
select throws_ok($$select public.pull_changes(4, 0)$$, '42501', null, 'anon is refused by pull_changes');
select throws_ok($$select public.delete_account()$$, '42501', null, 'anon is refused by delete_account');
reset role;

-- Rule 1: who may call.
set local role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated"}', true);
select throws_ok($$select public.push_changes(4, '{}')$$, 'PT401', null, 'no session: PT401');
select set_config('request.jwt.claims', '{"sub":"cccccccc-0000-0000-0000-00000000000c","role":"authenticated"}', true);
select throws_ok($$select public.push_changes(4, '{}')$$, 'PT401', null, 'a person that no longer exists: PT401');

select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select throws_ok($$select public.push_changes(3, '{}')$$, 'PT426', 'app_too_old', 'version 3: PT426 app_too_old');
select throws_ok($$select public.push_changes(null, '{}')$$, 'PT426', 'app_too_old', 'no version: PT426');
select lives_ok($$select public.push_changes(4, '{}')$$, 'version 4 is accepted');
select throws_ok($$select public.push_changes(4, '{"people": []}')$$, '22023', null, 'an unknown table: 22023');
select throws_ok($$select public.push_changes(4, '[]')$$, '22023', null, 'changes that are not an object: 22023');
select throws_ok($$select public.push_changes(4, '{"tasks": {}}')$$, '22023', null, 'rows that are not a list: 22023');
select throws_ok($$select public.push_changes(4, '{"tasks": [5]}')$$, '22023', null, 'a row that is not an object: 22023');
select throws_ok($$select public.push_changes(4, '{"tasks": [{"name": "x"}]}')$$, '22023', null, 'a row without an id: 22023');
select is((select count(*)::int from public.accounts), 1, 'A sees one account row after nothing was stored');

-- Rule 2: the first store creates the account and takes revision 1.
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2026-01-01T10:00:00.123456Z", "deleted_at": null,
    "name": "one", "type": "normal", "closing": "c", "goal": null, "messages": "[ 1,  2 ]", "steps": "[]",
    "usual_schedule_id": null, "supervision": "{\"a\": 1}", "alert": "fullScreen"}]} $$::jsonb),
  '{}'::jsonb, 'a new row is stored and nothing comes back');
select is((select revision from public.accounts), 1::bigint, 'the account took revision 1');
select is((select revision from public.tasks where id = 't1'), 1::bigint, 'the row has revision 1');
select is((select user_id::text from public.tasks where id = 't1'), 'aaaaaaaa-0000-0000-0000-00000000000a', 'the owner is A');
select is((select messages from public.tasks where id = 't1'), '[ 1,  2 ]', 'JSON text is kept byte for byte');
select is((select updated_at from public.tasks where id = 't1'), '2026-01-01T10:00:00.123456Z'::timestamptz, 'microseconds are kept');

-- Repeating is safe.
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2026-01-01T10:00:00.123456Z", "deleted_at": null,
    "name": "one", "type": "normal", "closing": "c", "goal": null, "messages": "[ 1,  2 ]", "steps": "[]",
    "usual_schedule_id": null, "supervision": "{\"a\": 1}", "alert": "fullScreen"}]} $$::jsonb),
  '{}'::jsonb, 'the same push twice returns no rows');
select is((select revision from public.accounts), 1::bigint, 'the same push twice does not move the revision');

-- Rule 3: the newer wins, a tie keeps what is stored, and the loser gets the winner.
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2026-01-01T10:00:00.123456Z", "name": "tie"}]} $$::jsonb) #>> '{tasks,0,name}',
  'one', 'a tie keeps the stored row and returns it');
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2025-12-31T10:00:00Z", "name": "older"}]} $$::jsonb) #>> '{tasks,0,name}',
  'one', 'an older change loses and the stored row comes back');
select is((select revision from public.accounts), 1::bigint, 'losing changes do not move the revision');
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2026-01-02T10:00:00Z", "name": "newer"}]} $$::jsonb),
  '{}'::jsonb, 'a newer change wins');
select is((select name from public.tasks where id = 't1'), 'newer', 'the newer name is stored');
select is((select revision from public.accounts), 2::bigint, 'the winner took revision 2');

-- Rule 5: a key that the request does not mention keeps its value.
select is((select supervision from public.tasks where id = 't1'), '{"a": 1}', 'supervision was not mentioned and is kept');
select is((select alert from public.tasks where id = 't1'), 'fullScreen', 'alert was not mentioned and is kept');
select is((select closing from public.tasks where id = 't1'), 'c', 'closing was not mentioned and is kept');
select public.push_changes(4, $$ {"tasks": [{"id": "t1", "updated_at": "2026-01-03T10:00:00Z", "supervision": null, "alert": null, "bogus": 7}]} $$::jsonb);
select is((select supervision from public.tasks where id = 't1'), null, 'a key sent as null clears the value');
select is((select alert from public.tasks where id = 't1'), null, 'alert sent as null clears the choice');
select is((select name from public.tasks where id = 't1'), 'newer', 'a key that is no column is ignored');

-- A bad row stores nothing of the request.
select throws_ok(
  $$select public.push_changes(4, '{"tasks": [
      {"id": "good", "updated_at": "2026-01-05T10:00:00Z", "name": "g", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"},
      {"id": "bad", "updated_at": "2026-01-05T10:00:00Z", "name": null, "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}],
    "routines": [{"id": "r-good", "updated_at": "2026-01-05T10:00:00Z", "name": "r"}]}')$$,
  '23502', null, 'a row with a null name fails');
select is((select count(*)::int from public.tasks where id in ('good', 'bad')), 0, 'nothing of the failed request is stored');
select is((select count(*)::int from public.routines), 0, 'no other table of the failed request is stored');
select is((select revision from public.accounts), 3::bigint, 'the failed request did not move the revision');
select throws_ok(
  $$select public.push_changes(4, '{"tasks": [{"id": "bad", "updated_at": "2026-01-05T10:00:00Z", "name": "x", "type": "normal", "closing": "c", "messages": "not json", "steps": "[]"}]}')$$,
  '23514', null, 'invalid JSON text fails the request');

-- One request, one revision, five tables.
select is(
  public.push_changes(4, $$ {
    "tasks": [{"id": "m1", "updated_at": "2026-02-01T10:00:00Z", "name": "m", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}],
    "schedules": [{"id": "s1", "updated_at": "2026-02-01T10:00:00Z", "weekdays": 3, "frequency": "{}", "reminder_minutes": 10}],
    "routines": [{"id": "r1", "updated_at": "2026-02-01T10:00:00Z", "name": "r"}],
    "routine_entries": [{"id": "e1", "updated_at": "2026-02-01T10:00:00Z", "routine_id": "r1", "task_id": "m1", "position": 0},
                        {"id": "e2", "updated_at": "2026-02-01T10:00:00Z", "routine_id": "r1", "task_id": "m1", "position": 1}],
    "activations": [{"id": "x1", "updated_at": "2026-02-01T10:00:00Z", "routine_id": "r1", "started_at": "2026-02-01T09:00:00Z"}]} $$::jsonb),
  '{}'::jsonb, 'a request with five tables is stored');
select is((select revision from public.accounts), 4::bigint, 'the whole request took one revision');
select is(
  (select count(distinct revision)::int from (
    select revision from public.tasks where id = 'm1' union all select revision from public.schedules
    union all select revision from public.routines union all select revision from public.routine_entries
    union all select revision from public.activations) r),
  1, 'every row of the request has the same revision');
select is((select count(*)::int from public.routine_entries where revision = 4), 2, 'two entries share the revision');

-- A repeated push of an old change cannot beat a later edit (what a device relies on).
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "rep", "updated_at": "2026-06-01T10:00:00Z", "name": "first", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb),
  '{}'::jsonb, 'a change with a past time is stored');
select public.push_changes(4, $$ {"tasks": [{"id": "rep", "updated_at": "2026-06-02T10:00:00Z", "name": "later"}]} $$::jsonb);
select revision as before_repeat from public.accounts \gset
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "rep", "updated_at": "2026-06-01T10:00:00Z", "name": "first", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb) #>> '{tasks,0,name}',
  'later', 'the repeated push returns the later row');
select is((select name from public.tasks where id = 'rep'), 'later', 'the later edit stays');
select is((select revision from public.accounts), :before_repeat::bigint, 'the revision does not move');

-- Rule 3: deletions.
select public.push_changes(4, $$ {"tasks": [{"id": "d1", "updated_at": "2026-03-01T10:00:00Z", "deleted_at": "2026-03-02T10:00:00Z",
  "name": "gone", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb);
select is((select deleted_at from public.tasks where id = 'd1'), '2026-03-02T10:00:00Z'::timestamptz, 'a deleted row can be stored as new');
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "d1", "updated_at": "2026-03-09T10:00:00Z", "deleted_at": null, "name": "edit"}]} $$::jsonb) #>> '{tasks,0,name}',
  'gone', 'an edit newer than a deletion is refused and the deleted row comes back');
select isnt((select deleted_at from public.tasks where id = 'd1'), null, 'the row stays deleted');
select is((select name from public.tasks where id = 'd1'), 'gone', 'its values stay too');

select public.push_changes(4, $$ {"tasks": [{"id": "d2", "updated_at": "2026-03-10T10:00:00Z", "name": "alive", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb);
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "d2", "updated_at": "2026-03-01T10:00:00Z", "deleted_at": "2026-03-01T10:00:00Z", "name": "dead"}]} $$::jsonb) #>> '{tasks,0,updated_at}',
  '2026-03-10T10:00:00+00:00', 'a deletion older than an edit deletes, and comes back with the larger time');
select is((select deleted_at from public.tasks where id = 'd2'), '2026-03-01T10:00:00Z'::timestamptz, 'the deletion was stored');
select is((select updated_at from public.tasks where id = 'd2'), '2026-03-10T10:00:00Z'::timestamptz, 'its update time is the larger of both');
select is((select name from public.tasks where id = 'd2'), 'dead', 'the deleting row wins whole');

-- Rule 4: the future is now.
select public.push_changes(4, $$ {"tasks": [{"id": "f1", "updated_at": "2100-01-01T00:00:00Z", "name": "future", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb);
select is((select updated_at from public.tasks where id = 'f1'), now(), 'a time in 2100 is stored as now');
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "f2", "updated_at": "2100-01-01T00:00:00Z", "name": "future", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb) #>> '{tasks,0,id}',
  'f2', 'the row with a changed time is returned');
select is(
  (public.push_changes(4, $$ {"tasks": [{"id": "f3", "updated_at": "2100-01-01T00:00:00Z", "deleted_at": "2200-01-01T00:00:00Z", "name": "future", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb) #>> '{tasks,0,deleted_at}')::timestamptz,
  now(), 'a deletion time in the future is returned as now');
select is((select deleted_at from public.tasks where id = 'f3'), now(), 'a deletion time in the future is stored as now');
select is((select updated_at from public.tasks where id = 'f3'), now(), 'and so is its update time');

-- The owner is the session, never the request.
select public.push_changes(4, $$ {"tasks": [{"id": "own", "user_id": "bbbbbbbb-0000-0000-0000-00000000000b", "revision": 999,
  "updated_at": "2026-04-01T10:00:00Z", "name": "mine", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb);
select is((select count(*)::int from public.tasks where id = 'own'), 1, 'the row with a user_id of B is stored for A');
select isnt((select revision from public.tasks where id = 'own'), 999::bigint, 'a revision in the request is ignored');

-- An id that B has is not B's row for A.
select is(
  public.push_changes(4, $$ {"tasks": [{"id": "shared", "updated_at": "2020-01-01T00:00:00Z", "name": "of A", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}]} $$::jsonb),
  '{}'::jsonb, 'A stores an id that B has, even with an older time');
select is((select name from public.tasks where id = 'shared'), 'of A', 'A reads their own row');
reset role;
select is((select name from public.tasks where id = 'shared' and user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'), 'of B', 'the row of B is untouched');
select is((select revision from public.accounts where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'), 5::bigint, 'the account of B is untouched');

select * from finish();
rollback;
