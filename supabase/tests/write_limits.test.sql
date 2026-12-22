begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(11);

insert into auth.users (id, instance_id, aud, role, email)
values ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com');

select ok(not has_function_privilege('authenticated', 'private.check_write_limits(jsonb)', 'execute'), 'authenticated cannot execute the limits helper');
select ok(not has_function_privilege('anon', 'private.check_write_limits(jsonb)', 'execute'), 'anon cannot execute the limits helper');

-- n tasks, each a valid row, with names of name_bytes bytes.
create function pg_temp.tasks(n int, name_bytes int default 1) returns jsonb language sql as $$
  select jsonb_build_object('tasks', coalesce(jsonb_agg(jsonb_build_object(
    'id', 't' || i, 'updated_at', '2026-01-01T10:00:00Z', 'deleted_at', null,
    'name', repeat('x', name_bytes), 'type', 'other', 'closing', 'optionalNote',
    'messages', '[]', 'steps', '[]')), '[]'::jsonb))
  from generate_series(1, n) i
$$;
grant execute on function pg_temp.tasks(int, int) to authenticated;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);

-- Rows: counted across the tables of the request.
select lives_ok($$select public.push_changes(4, pg_temp.tasks(5000))$$, '5000 rows are taken');
select is((select count(*)::int from public.tasks), 5000, 'and stored');
select throws_ok($$select public.push_changes(4, pg_temp.tasks(5001))$$, '22023', 'too many rows in one request: 5001 (at most 5000)', '5001 rows: 22023');
select throws_ok(
  $$select public.push_changes(4, pg_temp.tasks(4000) || jsonb_build_object('routines', (
      select jsonb_agg(jsonb_build_object('id', 'r' || i, 'updated_at', '2026-01-01T10:00:00Z', 'name', 'r'))
      from generate_series(1, 1001) i)))$$,
  '22023', null, 'rows of several tables are counted together');
select is((select revision from public.accounts), 1::bigint, 'a refused request stores nothing');

-- Fields: the bytes in UTF-8, of text and of JSON kept as text.
select lives_ok($$select public.push_changes(4, pg_temp.tasks(1, 1048576))$$, 'a field of 1 MiB is taken');
select throws_ok($$select public.push_changes(4, pg_temp.tasks(1, 1048577))$$, '22023', 'a field is larger than 1 MiB', 'a field over 1 MiB: 22023');
select throws_ok(
  $$select public.push_changes(4, jsonb_build_object('tasks', jsonb_build_array(jsonb_build_object(
      'id', 'u', 'updated_at', '2026-01-01T10:00:00Z', 'name', 'u', 'type', 'other', 'closing', 'c',
      'messages', '[]', 'steps', (select jsonb_agg(repeat('é', 1000)) from generate_series(1, 525))::text))))$$,
  '22023', null, 'JSON text counts its bytes, not its characters');
select throws_ok(
  $$select public.push_changes(4, jsonb_build_object('schedules', jsonb_build_array(jsonb_build_object(
      'id', 's', 'updated_at', '2026-01-01T10:00:00Z', 'weekdays', 1,
      'frequency', jsonb_build_object('x', repeat('y', 1048576))))))$$,
  '22023', null, 'a field sent as JSON instead of text counts too');

reset role;
select * from finish();
rollback;
