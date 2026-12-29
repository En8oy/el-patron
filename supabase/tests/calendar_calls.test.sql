-- The choices that a device pushes together call the function of the calendars once,
-- and those of a later transaction call it again. That needs two transactions in the
-- same session, as those of the API have. The first removes what it made before it ends,
-- so that nothing of the test stays, and the second is rolled back.

create function pg_temp.start() returns void language plpgsql as $$
declare
  v_user constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
begin
  insert into auth.users (id, instance_id, aud, role, email)
  values (v_user, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com');
  perform vault.create_secret('http://calls.invalid/tick', 'calendar_url');
  perform vault.create_secret('the-key', 'calendar_key');
  perform public.calendar_connected(v_user, 'acc', 'google-1', 'a@gmail.com', 'secret');
  perform public.calendar_store_list(v_user, 'acc', (
    select jsonb_agg(jsonb_build_object('id', 'c' || n, 'google_id', 'g' || n, 'name', 'n', 'is_primary', 0)) from generate_series(1, 10) n));
end
$$;
-- Turns on the calendars between two numbers, in one push.
create function pg_temp.turn_on(p_from int, p_to int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
  set local role authenticated;
  perform public.push_changes(5, jsonb_build_object('calendar_choices', (
    select jsonb_agg(jsonb_build_object('id', 'c' || n, 'updated_at', now(), 'is_on', 1, 'mode', 'notification')) from generate_series(p_from, p_to) n)));
  reset role;
end
$$;
create function pg_temp.calls() returns int language sql as $$
  select count(*)::int from net.http_request_queue where url = 'http://calls.invalid/tick'
$$;
create function pg_temp.due() returns int language sql as $$
  select count(*)::int from private.calendar_watches where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and due_at <= now()
$$;

begin;
select pg_temp.start() \g /dev/null
select pg_temp.turn_on(1, 10) \g /dev/null
select pg_temp.calls() as first_calls, pg_temp.due() as first_due \gset
delete from net.http_request_queue where url = 'http://calls.invalid/tick';
delete from vault.secrets where name in ('calendar_url', 'calendar_key');
delete from auth.users where id = 'aaaaaaaa-0000-0000-0000-00000000000a';
delete from private.calendar_undos where access = 'secret';
commit;

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(5);
select is(:first_due, 10, 'ten calendars are turned on together');
select is(:first_calls, 1, 'with one call');
select pg_temp.start();
select pg_temp.turn_on(1, 1);
select is(pg_temp.calls(), 1, 'a choice of a later transaction calls again');
select pg_temp.turn_on(2, 3);
select is(pg_temp.calls(), 1, 'and once, though that transaction pushes twice');
select is(pg_temp.due(), 3, 'as the call finds everything that is due when the transaction ends');
select * from finish();
rollback;
