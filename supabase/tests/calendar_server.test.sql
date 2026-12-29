begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(227);

insert into auth.users (id, instance_id, aud, role, email)
values
  ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'b@example.com');
\set a '''aaaaaaaa-0000-0000-0000-00000000000a''::uuid'
\set b '''bbbbbbbb-0000-0000-0000-00000000000b''::uuid'

-- The time does not move inside a transaction, so the tests move the stored
-- times back instead.

create function pg_temp.revision(p_user uuid) returns bigint language sql as $$
  select revision from public.accounts where user_id = p_user
$$;
-- A new claim of one calendar, whatever claim or wait it had.
create function pg_temp.claim(p_user uuid, p_calendar text) returns uuid language plpgsql as $$
declare
  v_claim uuid;
begin
  update private.calendar_watches set due_at = now(), claim = null, claimed_until = null where user_id = p_user and calendar_id = p_calendar;
  select c.claim into v_claim from public.calendar_claim(100, p_user) c where c.calendar_id = p_calendar;
  return v_claim;
end
$$;
create function pg_temp.event(p_id text, p_name text) returns jsonb language sql as $$
  select jsonb_build_object('id', p_id, 'series_id', null, 'name', p_name, 'place', 'room', 'all_day', 0,
    'starts_at', '2100-01-01T10:00:00-06:00', 'ends_at', '2100-01-01T11:00:00-06:00', 'first_day', null, 'last_day', null)
$$;
-- Each push is as in a transaction of its own, which calls once.
create function pg_temp.push_choice(p_user uuid, p_choice jsonb) returns jsonb language plpgsql as $$
declare
  v_back jsonb;
begin
  perform set_config('calendar.called', '', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  set local role authenticated;
  v_back := public.push_changes(5, jsonb_build_object('calendar_choices', jsonb_build_array(p_choice)));
  reset role;
  return v_back;
end
$$;
create function pg_temp.pull(p_user uuid, p_since bigint) returns jsonb language plpgsql as $$
declare
  v_answer jsonb;
begin
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  set local role authenticated;
  v_answer := public.pull_changes(5, p_since);
  reset role;
  return v_answer;
end
$$;
-- What is queued for the function of the calendars.
create function pg_temp.calls() returns int language sql as $$
  select count(*)::int from net.http_request_queue where url = 'http://calendar.invalid/tick'
$$;

-- Who can reach it.
create temp table server_functions (signature text) on commit drop;
insert into server_functions values
  ('calendar_begin(uuid, text, text, text)'), ('calendar_return_to(text)'), ('calendar_take_login(uuid, text)'),
  ('calendar_connected(uuid, text, text, text, text)'), ('calendar_store_list(uuid, text, jsonb)'),
  ('calendar_accounts_to_list(int)'), ('calendar_claim(int, uuid)'),
  ('calendar_store_events(uuid, text, uuid, jsonb)'), ('calendar_failed(uuid, text, uuid)'),
  ('calendar_access_lost(uuid, text, text)'), ('calendar_channel(uuid, text, text, text, text, timestamptz)'),
  ('calendar_noticed(text, text, text)'), ('calendar_disconnect(uuid, text)'),
  ('calendar_to_undo(int)'), ('calendar_undone(uuid)'), ('calendar_accounts_of(uuid)'), ('calendar_google_in_use(text)');
select ok(has_function_privilege('service_role', 'public.' || signature, 'execute')
  and not has_function_privilege('anon', 'public.' || signature, 'execute')
  and not has_function_privilege('authenticated', 'public.' || signature, 'execute'),
  'only the server executes ' || signature) from server_functions;
select ok((select prosecdef and proconfig @> array['search_path=""'] from pg_proc where oid = ('public.' || signature)::regprocedure),
  signature || ' runs as its owner, with an empty search_path') from server_functions;
select is(
  (select array_agg(p.proname::text order by p.proname::text) from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.proname like 'calendar%'),
  (select array_agg(split_part(signature, '(', 1) order by split_part(signature, '(', 1)) from server_functions),
  'there is no other function of the calendars in the API');
select is(
  (select array_agg(p.proname::text order by p.proname::text) from pg_proc p
    where p.pronamespace = 'private'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')),
  array['check_session', 'pulled_tables'], 'a person executes no new function of private');
select is((select count(*)::int from pg_proc p
    where p.pronamespace = 'private'::regnamespace and has_function_privilege('anon', p.oid, 'execute')),
  0, 'and anon none at all');
select ok(not has_table_privilege(r, 'private.' || t, 'select, insert, update, delete'), r || ' cannot touch ' || t)
from unnest(array['anon', 'authenticated', 'service_role']) r,
  unnest(array['calendar_logins', 'calendar_access', 'calendar_watches', 'calendar_undos']) t;
set local role authenticated;
select throws_ok($$select public.calendar_claim(1)$$, '42501', null, 'a person cannot claim');
select throws_ok($$select * from private.calendar_access$$, '42501', null, 'a person cannot read the accesses');
reset role;

-- A login.
select public.calendar_begin(:a, 'h1', 'v1', 'elpatron://calendar');
select is(public.calendar_return_to('h1'), 'elpatron://calendar', 'a state knows where to return');
select is(public.calendar_return_to('h1'), 'elpatron://calendar', 'and asking does not spend it');
select is(public.calendar_return_to('nope'), null, 'an unknown state returns nowhere');
select is(public.calendar_take_login(:b, 'h1'), null, 'a state is not of another person');
select is(public.calendar_take_login(:a, 'h1'), 'v1', 'its person takes the verifier, also after another tried');
select is(public.calendar_take_login(:a, 'h1'), null, 'only once');
select is(public.calendar_return_to('h1'), null, 'a spent state returns nowhere');
select public.calendar_begin(:a, 'h2', 'v2', 'r');
update private.calendar_logins set created_at = now() - interval '9 minutes 59 seconds';
select is(public.calendar_return_to('h2'), 'r', 'a state lives almost 10 minutes');
update private.calendar_logins set created_at = now() - interval '10 minutes';
select is(public.calendar_return_to('h2'), null, 'after 10 minutes it returns nowhere');
select is(public.calendar_take_login(:a, 'h2'), null, 'and gives no verifier');

-- Connecting, as the server does it.
set local role service_role;
select public.calendar_connected(:a, 'acc', 'google-1', 'a@gmail.com', 'secret-a');
select public.calendar_store_list(:a, 'acc', '[
  {"id": "main", "google_id": "g-main", "name": "Main", "is_primary": 1},
  {"id": "work", "google_id": "g-work", "name": "Work", "is_primary": 0}]');
reset role;
select results_eq(
  format('select id, email, state, deleted_at, revision from public.calendar_accounts where user_id = %L', :a),
  $$values ('acc', 'a@gmail.com', 'connected', null::timestamptz, 1::bigint)$$, 'the account is connected, with the first revision');
select results_eq(
  format('select id, name, is_primary, revision from public.calendars where user_id = %L order by id', :a),
  $$values ('main', 'Main', 1, 2::bigint), ('work', 'Work', 0, 2::bigint)$$, 'the list is stored in one revision');
select results_eq(
  format('select id, is_on, mode, warning_minutes from public.calendar_choices where user_id = %L', :a),
  $$values ('main', 1, 'notification', null::int)$$, 'only the primary gets a choice');
select is(pg_temp.revision(:a), 2::bigint, 'the counter is at that revision');
select public.calendar_store_list(:a, 'acc', '[
  {"id": "main", "google_id": "g-main", "name": "Main", "is_primary": 1},
  {"id": "work", "google_id": "g-work", "name": "Work", "is_primary": 0}]');
select public.calendar_connected(:a, 'acc', 'google-1', 'a@gmail.com', 'secret-a');
select is(pg_temp.revision(:a), 2::bigint, 'the same list and the same account do not move it');
select throws_ok(format('select public.calendar_store_list(%L, ''acc'', null)', :a), '22023', null, 'a list that is not one deletes nothing: it is refused');
select throws_ok($$select public.calendar_connected('cccccccc-0000-0000-0000-00000000000c', 'acc', 'google-1', 'c@gmail.com', 's')$$,
  'PT401', null, 'nobody connects for a person who is gone');

-- The list once a day.
update private.calendar_access set listed_at = now() - interval '23 hours';
select is((select count(*)::int from public.calendar_accounts_to_list(10)), 0, 'a list of today is not read again');
update private.calendar_access set listed_at = now() - interval '25 hours';
select results_eq('select * from public.calendar_accounts_to_list(10)', format('values (%L::uuid, ''acc'', ''secret-a'')', :a), 'one of yesterday is');
select is((select count(*)::int from public.calendar_accounts_to_list(0)), 0, 'up to the limit');

-- Claims.
create temp table claimed on commit drop as select * from public.calendar_claim(10);
select results_eq('select user_id, calendar_id, account_id, google_id, access, channel_id from claimed',
  format('values (%L::uuid, ''main'', ''acc'', ''g-main'', ''secret-a'', null::text)', :a), 'only the calendar that is on is claimed');
select is((select count(*)::int from public.calendar_claim(10)), 0, 'a claimed calendar is not claimed again');
update private.calendar_watches set claimed_until = claimed_until - interval '2 minutes 59 seconds';
select is((select count(*)::int from public.calendar_claim(10)), 0, 'not before 3 minutes');
update private.calendar_watches set claimed_until = claimed_until - interval '1 second';
select is((select count(*)::int from public.calendar_claim(10, :b)), 0, 'nor for another person');
select is((select count(*)::int from public.calendar_claim(0)), 0, 'nor over the limit');
select is((select count(*)::int from public.calendar_claim(10, :a) c where c.claim <> (select claim from claimed)), 1, 'after 3 minutes it is, with another claim');
select is(public.calendar_store_events(:a, 'main', (select claim from claimed), jsonb_build_array(pg_temp.event('e1', 'one'))), false, 'the old claim stores nothing');
select is((select count(*)::int from public.calendar_events), 0, 'really nothing');
select public.calendar_failed(:a, 'main', (select claim from claimed));
select is((select failures from private.calendar_watches where calendar_id = 'main'), 1, 'nor does its failure count again: it was counted when its time ran out');

-- Storing what was read.
select pg_temp.claim(:a, 'main') as claim \gset
select is(public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'two'))), true, 'the current claim stores');
select is(pg_temp.revision(:a), 3::bigint, 'with one more revision');
select results_eq('select id, calendar_id, name, place, starts_at, revision from public.calendar_events order by id',
  $$values ('e1', 'main', 'one', 'room', '2100-01-01T16:00:00Z'::timestamptz, 3::bigint), ('e2', 'main', 'two', 'room', '2100-01-01T16:00:00Z'::timestamptz, 3::bigint)$$, 'the events are there');
select is((select due_at from private.calendar_watches where calendar_id = 'main'), now() + interval '30 minutes', 'it is due in 30 minutes');
select is((select count(*)::int from public.calendar_claim(10)), 0, 'so nobody claims it now');
select is(public.calendar_store_events(:a, 'main', :'claim', '[]'), false, 'a claim is spent on storing');

select pg_temp.claim(:a, 'main') as claim \gset
select is(public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(
  pg_temp.event('e1', 'one') || '{"starts_at": "2100-01-01T16:00:00Z", "ends_at": "2100-01-01T17:00:00+00:00"}', pg_temp.event('e2', 'two'))), true, 'the same events, one with its times in UTC');
select is(pg_temp.revision(:a), 3::bigint, 'do not move the revision');
select pg_temp.claim(:a, 'main') as claim \gset
select throws_ok(format('select public.calendar_store_events(%L, ''main'', %L, null)', :a, :'claim'), '22023', null, 'events that are not a list are refused');
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select is(pg_temp.revision(:a), 4::bigint, 'a changed event moves it once');
select results_eq('select id, name, revision from public.calendar_events order by id',
  $$values ('e1', 'one', 3::bigint), ('e2', 'changed', 4::bigint)$$, 'and only that row takes the new one');
select pg_temp.claim(:a, 'main') as claim \gset
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one')));
select results_eq('select id, deleted_at, revision, starts_at is not null from public.calendar_events order by id',
  $$values ('e1', null::timestamptz, 3::bigint, true), ('e2', now(), 5::bigint, true)$$, 'a missing event is deleted, and keeps its times');
select pg_temp.claim(:a, 'main') as claim \gset
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one')));
select is(pg_temp.revision(:a), 5::bigint, 'it is not deleted twice');
select pg_temp.claim(:a, 'main') as claim \gset
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select results_eq('select id, deleted_at, revision from public.calendar_events order by id',
  $$values ('e1', null::timestamptz, 3::bigint), ('e2', null, 6::bigint)$$, 'one that returns is not deleted any more');

-- What is missing because it ended before the window stays as it was.
insert into public.calendar_events (user_id, id, updated_at, revision, calendar_id, all_day, starts_at, ends_at, first_day, last_day)
select :a, id, now() - interval '1 day', 6, 'main', all_day, now() - starts, now() - ends,
  case when all_day = 1 then to_char(now() - interval '9 days', 'YYYY-MM-DD') end, to_char(now() - last, 'YYYY-MM-DD')
from (values
  ('hours-left', 0, interval '50 hours', interval '49 hours', null::interval),
  ('hours-in', 0, interval '50 hours', interval '47 hours', null),
  ('instant-left', 0, interval '49 hours', null, null),
  ('instant-in', 0, interval '47 hours', null, null),
  ('days-left', 1, null, null, interval '3 days'),
  ('days-margin', 1, null, null, interval '2 days'),
  ('days-in', 1, null, null, interval '1 day')) v (id, all_day, starts, ends, last);
select pg_temp.claim(:a, 'main') as claim \gset
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select results_eq($$select id, revision, updated_at < now() from public.calendar_events where deleted_at is null and id not in ('e1', 'e2') order by id$$,
  $$values ('days-left', 6::bigint, true), ('days-margin', 6, true), ('hours-left', 6, true), ('instant-left', 6, true)$$,
  'events that ended more than 2 days ago are left as they are, with a day of margin for those of all day');
select results_eq($$select id, revision from public.calendar_events where deleted_at is not null order by id$$,
  $$values ('days-in', 7::bigint), ('hours-in', 7), ('instant-in', 7)$$, 'the other missing ones are deleted');
delete from public.calendar_events where id not in ('e1', 'e2');
update public.accounts set revision = 6 where user_id = :a;

-- Channels and notices.
select is(public.calendar_channel(:a, 'main', 'ch1', 'tok1', 'res1', now() + interval '7 days'), true, 'the channel of a calendar that is on is kept');
select is(public.calendar_noticed('other', 'tok1', 'res1'), false, 'a notice of an unknown channel is ignored');
select is(public.calendar_noticed('ch1', 'other', 'res1'), false, 'and one with another token');
select is(public.calendar_noticed('ch1', 'tok1', 'other'), false, 'and one of another resource');
select is(public.calendar_noticed('ch1', null, 'res1'), false, 'and one without a token');
select is((select count(*)::int from public.calendar_claim(10)), 0, 'none makes it due');
select is(public.calendar_noticed('ch1', 'tok1', 'res1'), true, 'a good notice is accepted');
select results_eq('select claim is not null, channel_id, resource_id, channel_expires_at from public.calendar_claim(10)',
  $$values (true, 'ch1', 'res1', now() + interval '7 days')$$, 'and makes it due');
select claim from private.calendar_watches where calendar_id = 'main' \gset
select is(public.calendar_noticed('ch1', 'tok1', 'res1'), true, 'a notice can come during the reading');
select is((select count(*)::int from public.calendar_claim(10)), 0, 'which does not start another');
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select claim from public.calendar_claim(10) \gset
select is((select claim from private.calendar_watches where calendar_id = 'main'), :'claim', 'it is due at once when that one ends');
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select is((select count(*)::int from public.calendar_claim(10)), 0, 'and only once more');
select public.calendar_channel(:a, 'main', 'ch2', 'tok2', 'res1', now() + interval '7 days');
select results_eq('select access, channels, revoke from public.calendar_to_undo(10)',
  $$values ('secret-a', '[{"channel_id": "ch1", "resource_id": "res1"}]'::jsonb, false)$$, 'a renewed channel leaves the old one to stop');
select is(public.calendar_noticed('ch1', 'tok1', 'res1'), false, 'and the old one is unknown');
select public.calendar_undone(id) from public.calendar_to_undo(10);
select is((select count(*)::int from private.calendar_undos), 0, 'what is undone leaves the list');

-- Failures.
create temp table waits (n int, wait interval) on commit drop;
do $$
declare
  v_a constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
begin
  for n in 1..8 loop
    perform public.calendar_failed(v_a, 'main', pg_temp.claim(v_a, 'main'));
    insert into waits select n, due_at - now() from private.calendar_watches where calendar_id = 'main';
  end loop;
end $$;
select is((select array_agg(extract(epoch from wait)::int / 60 order by n) from waits), array[1, 2, 4, 8, 16, 30, 30, 30], 'it waits longer after each failure, up to 30 minutes');
select is((select silent_since from public.calendars where id = 'main'), null, 'without news for less than 2 hours nothing is said');
select is(pg_temp.revision(:a), 6::bigint, 'and the revision stays');
update private.calendar_watches set read_at = now() - interval '2 hours' where calendar_id = 'main';
select public.calendar_failed(:a, 'main', pg_temp.claim(:a, 'main'));
select results_eq($$select silent_since, revision from public.calendars where id = 'main'$$,
  $$values (now() - interval '2 hours', 7::bigint)$$, 'after 2 hours it says since when');
select public.calendar_failed(:a, 'main', pg_temp.claim(:a, 'main'));
select is(pg_temp.revision(:a), 7::bigint, 'once');
select pg_temp.claim(:a, 'main') as claim \gset
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select results_eq($$select silent_since, revision from public.calendars where id = 'main'$$,
  $$values (null::timestamptz, 8::bigint)$$, 'a good reading takes it away');
select public.calendar_failed(:a, 'main', pg_temp.claim(:a, 'main'));
select is((select due_at from private.calendar_watches where calendar_id = 'main'), now() + interval '1 minute', 'and the waits start again');

-- A reading that ends without saying anything is a failure too, counted when its calendar is taken again.
select pg_temp.claim(:a, 'main') as claim \gset
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select pg_temp.claim(:a, 'main') as claim \gset
update private.calendar_watches set claimed_until = now() where calendar_id = 'main';
select is((select count(*)::int from public.calendar_claim(0)) + (select failures from private.calendar_watches where calendar_id = 'main'), 0, 'a calendar that is not taken counts nothing');
select is((select claim <> :'claim' from public.calendar_claim(10)), true, 'a calendar whose reading never ended is claimed');
select results_eq($$select w.failures, w.due_at <= now(), c.silent_since, c.revision from private.calendar_watches w join public.calendars c on c.id = w.calendar_id where c.id = 'main'$$,
  $$values (1, true, null::timestamptz, 8::bigint)$$, 'and it counts as a failure, of which nothing is said yet');
update private.calendar_watches set claimed_until = now(), read_at = now() - interval '2 hours' where calendar_id = 'main';
select is((select count(*)::int from public.calendar_claim(10)), 1, 'it is claimed again');
select results_eq($$select w.failures, c.silent_since, c.revision from private.calendar_watches w join public.calendars c on c.id = w.calendar_id where c.id = 'main'$$,
  $$values (2, now() - interval '2 hours', 9::bigint)$$, 'and after 2 hours it says since when');
select is(pg_temp.revision(:a), 9::bigint, 'which a device pulls');
select claim from private.calendar_watches where calendar_id = 'main' \gset
select public.calendar_failed(:a, 'main', :'claim');
select is((select due_at from private.calendar_watches where calendar_id = 'main'), now() + interval '4 minutes', 'the next wait counts all of them');
select pg_temp.claim(:a, 'main') as claim \gset
select public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'one'), pg_temp.event('e2', 'changed')));
select results_eq($$select w.failures, c.silent_since from private.calendar_watches w join public.calendars c on c.id = w.calendar_id where c.id = 'main'$$,
  $$values (0, null::timestamptz)$$, 'a good reading clears both');

-- The secrets of the call.
select is((select count(*)::int from net.http_request_queue), 0, 'without its secrets nothing was called');
select private.call_calendar();
select is((select count(*)::int from net.http_request_queue), 0, 'not even when asked');
select vault.create_secret('http://calendar.invalid/tick', 'calendar_url') \g /dev/null
select private.call_calendar();
select is((select count(*)::int from net.http_request_queue), 0, 'nor with only one of them');
select vault.create_secret('the-key', 'calendar_key') \g /dev/null
select private.call_calendar();
select results_eq($$select method::text, url, headers ->> 'x-calendar-key' from net.http_request_queue$$,
  $$values ('POST', 'http://calendar.invalid/tick', 'the-key')$$, 'with both, one request goes to that address with the key');
delete from net.http_request_queue;

-- A choice turns a calendar on.
select is(pg_temp.push_choice(:a, '{"id": "work", "updated_at": "2026-01-02T10:00:00Z", "is_on": 0, "mode": "onlySeen"}'), '{}'::jsonb, 'a choice that is off is stored');
select is(pg_temp.calls(), 0, 'and calls nobody');
select is(pg_temp.claim(:a, 'nothing'), null, 'an unknown calendar has no claim');
select pg_temp.push_choice(:a, '{"id": "work", "updated_at": "2026-01-03T10:00:00Z", "is_on": 1}');
select is((select due_at from private.calendar_watches where calendar_id = 'work'), now(), 'turning a calendar on makes it due');
select is(pg_temp.calls(), 1, 'and calls the server');
select pg_temp.claim(:a, 'work') as claim \gset
select pg_temp.push_choice(:a, '{"id": "work", "updated_at": "2026-01-04T10:00:00Z", "mode": "fullScreen", "warning_minutes": 5}');
select is(pg_temp.calls(), 1, 'another mode does not call it');
select is(public.calendar_store_events(:a, 'work', :'claim', jsonb_build_array(pg_temp.event('w1', 'work'), pg_temp.event('w2', 'work'))), true, 'nor stops the reading');
select public.calendar_channel(:a, 'work', 'chw', 'tokw', 'resw', now() + interval '7 days');
select pg_temp.push_choice(:a, '{"id": "unknown", "updated_at": "2026-01-03T10:00:00Z", "is_on": 1, "mode": "notification"}');
select is(pg_temp.calls(), 1, 'a choice of a calendar that is not there calls nobody');

-- And off.
select pg_temp.claim(:a, 'work') as claim \gset
select pg_temp.revision(:a) as before \gset
select is(pg_temp.push_choice(:a, '{"id": "work", "updated_at": "2026-01-05T10:00:00Z", "is_on": 0}'), '{}'::jsonb, 'a calendar is turned off');
select is(pg_temp.revision(:a), :before::bigint + 1, 'which moves the counter once');
select is(pg_temp.pull(:a, :before) - 'now' - 'rows', jsonb_build_object('revision', :before::bigint + 1, 'more', false), 'a device that had everything pulls that revision');
select is((select jsonb_agg(jsonb_build_array(e ->> 'id', e ->> 'deleted_at' is not null) order by e ->> 'id')
    from jsonb_array_elements(pg_temp.pull(:a, :before) #> '{rows,calendar_events}') e),
  '[["w1", true], ["w2", true]]'::jsonb, 'with its events deleted, and no other');
select is(pg_temp.pull(:a, :before) #>> '{rows,calendar_choices,0,is_on}', '0', 'and the choice');
select is(pg_temp.pull(:a, :before::bigint + 1) #> '{rows,calendar_events}', '[]'::jsonb, 'nothing is left for later');
select results_eq('select access, channels, revoke from public.calendar_to_undo(10)',
  $$values ('secret-a', '[{"channel_id": "chw", "resource_id": "resw"}]'::jsonb, false)$$, 'its channel is to be stopped, and the access stays');
select is(public.calendar_noticed('chw', 'tokw', 'resw'), false, 'its notices are ignored');
select is(public.calendar_store_events(:a, 'work', :'claim', jsonb_build_array(pg_temp.event('w1', 'back'))), false, 'a reading that was running stores nothing');
select is((select count(*)::int from public.calendar_events where calendar_id = 'work' and deleted_at is null), 0, 'really nothing');
select public.calendar_undone(id) from public.calendar_to_undo(10);
select is(public.calendar_channel(:a, 'work', 'late', 'tok', 'res', now() + interval '7 days'), false, 'a channel that opens late is for the caller to stop');
select is((select channel_id from private.calendar_watches where calendar_id = 'work'), null, 'and is not kept');
select is((select count(*)::int from private.calendar_undos), 0, 'nor listed, as the caller stops it');
select is(pg_temp.calls(), 1, 'turning off calls nobody');
select pg_temp.push_choice(:a, '{"id": "work", "updated_at": "2026-01-06T10:00:00Z", "is_on": 1}');
select pg_temp.claim(:a, 'work') as claim \gset
select public.calendar_store_events(:a, 'work', :'claim', jsonb_build_array(pg_temp.event('w1', 'work')));
select is((select deleted_at from public.calendar_events where id = 'w1'), null, 'turned on again, its events return');
select public.calendar_channel(:a, 'work', 'chw2', 'tokw', 'resw', now() + interval '7 days');

-- A calendar that leaves the list.
select pg_temp.claim(:a, 'work') as claim \gset
select pg_temp.revision(:a) as before \gset
select public.calendar_store_list(:a, 'acc', '[{"id": "main", "google_id": "g-main", "name": "Renamed", "is_primary": 1}]');
select results_eq('select id, name, deleted_at, revision from public.calendars order by id',
  format('values (''main'', ''Renamed'', null::timestamptz, %1$s::bigint), (''work'', '''', now(), %1$s::bigint)', :before::bigint + 1), 'one is renamed and the missing one deleted, in one revision');
select results_eq($$select deleted_at, revision from public.calendar_events where id = 'w1'$$,
  format('values (now(), %s::bigint)', :before::bigint + 1), 'with its events');
select is((select is_on from public.calendar_choices where id = 'work'), 1, 'its choice stays');
select results_eq('select channels from public.calendar_to_undo(10)', $$values ('[{"channel_id": "chw2", "resource_id": "resw"}]'::jsonb)$$, 'and its channel is to be stopped');
select public.calendar_undone(id) from public.calendar_to_undo(10);
select is(public.calendar_store_events(:a, 'work', :'claim', '[]'), false, 'its reading stores nothing');
select is(public.calendar_channel(:a, 'work', 'late', 'tok', 'res', now() + interval '7 days'), false, 'nor is a channel kept that opens after it left');
select public.calendar_store_list(:a, 'acc', '[
  {"id": "main", "google_id": "g-main", "name": "Main", "is_primary": 1},
  {"id": "work", "google_id": "g-work", "name": "Work", "is_primary": 0}]');
select is((select due_at from private.calendar_watches where calendar_id = 'work'), now(), 'when it returns it is due, because its choice is on');

-- The access is lost.
select pg_temp.claim(:a, 'main') as claim \gset
select pg_temp.revision(:a) as before \gset
select public.calendar_access_lost(:a, 'acc', 'secret-a');
select public.calendar_access_lost(:a, 'acc', 'secret-a');
select results_eq('select state, revision from public.calendar_accounts', format('values (''reconnect'', %s::bigint)', :before::bigint + 1), 'the account asks to be connected again, once');
select is((select count(*)::int from public.calendar_events where calendar_id = 'main' and deleted_at is null), 2, 'its events stay');
select is(public.calendar_store_events(:a, 'main', :'claim', '[]'), false, 'what was running stores nothing');
update private.calendar_watches set due_at = now();
update private.calendar_access set listed_at = null;
select is((select count(*)::int from public.calendar_claim(10)), 0, 'its calendars are not claimed');
select is((select count(*)::int from public.calendar_accounts_to_list(10)), 0, 'nor its list read');
update private.calendar_watches set due_at = now() + interval '30 minutes';
select public.calendar_connected(:a, 'acc', 'google-1', 'a@gmail.com', 'secret-a2');
select is((select state from public.calendar_accounts), 'connected', 'connecting takes it back');
select set_eq('select calendar_id, access from public.calendar_claim(10)', $$values ('main', 'secret-a2'), ('work', 'secret-a2')$$, 'and its calendars are due, with the new access');
select claim from private.calendar_watches where calendar_id = 'main' \gset
select pg_temp.revision(:a) as before \gset
select public.calendar_access_lost(:a, 'acc', 'secret-a');
select public.calendar_access_lost(:a, 'acc', null);
select is((select state from public.calendar_accounts), 'connected', 'a late reading that lost the old access does not take it away');
select is(pg_temp.revision(:a), :before::bigint, 'and changes nothing');
select is((select claim from private.calendar_watches where calendar_id = 'main'), :'claim', 'nor stops the reading with the new one');
select is((select count(*)::int from private.calendar_undos), 0, 'the replaced access is not revoked, as that would revoke the new one');

-- Disconnecting, with another person on the same Google account.
select public.calendar_connected(:b, 'acc', 'google-1', 'a@gmail.com', 'secret-b');
select public.calendar_store_list(:b, 'acc', '[{"id": "main", "google_id": "g-main", "name": "Main", "is_primary": 1}]');
select public.calendar_store_events(:b, 'main', pg_temp.claim(:b, 'main'), jsonb_build_array(pg_temp.event('e1', 'one')));
select pg_temp.revision(:b) as before_b \gset
insert into public.event_choices (user_id, id, updated_at, revision, mode) values (:a, 'e1', now(), 1, 'onlySeen');
update public.calendar_choices set updated_at = now() - interval '1 hour' where user_id = :a and id = 'main';
select pg_temp.push_choice(:a, '{"id": "main", "updated_at": "2100-01-01T00:00:00Z", "mode": "fullScreen", "warning_minutes": 15}');
select pg_temp.claim(:a, 'main') as claim \gset
select pg_temp.revision(:a) as before \gset
select public.calendar_disconnect(:a, 'acc');
select is(pg_temp.revision(:a), :before::bigint + 1, 'disconnecting moves the counter once');
select is((select count(*)::int from (
    select deleted_at from public.calendar_accounts where user_id = :a
    union all select deleted_at from public.calendars where user_id = :a
    union all select deleted_at from public.calendar_events where user_id = :a) r where deleted_at is null), 0, 'the account, its calendars and its events are deleted');
select results_eq(format('select id, is_on, mode from public.calendar_choices where user_id = %L and id in (''main'', ''work'') and deleted_at is null order by id', :a),
  $$values ('main', 1, 'fullScreen'), ('work', 1, 'fullScreen')$$, 'the choices of its calendars stay');
select is((select mode from public.event_choices where user_id = :a and id = 'e1' and deleted_at is null), 'onlySeen', 'and those of its events');
select is((select count(*)::int from private.calendar_access where user_id = :a), 0, 'its access is gone');
select is(public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'back'))), false, 'a reading that was running stores nothing');
select public.calendar_store_list(:a, 'acc', '[{"id": "main", "google_id": "g-main", "name": "Main", "is_primary": 1}]');
select public.calendar_failed(:a, 'main', :'claim');
select public.calendar_access_lost(:a, 'acc', 'secret-a2');
select public.calendar_disconnect(:a, 'acc');
select is(pg_temp.revision(:a), :before::bigint + 1, 'nor a list, nor a failure, nor disconnecting twice');
select is(public.calendar_channel(:a, 'main', 'late', 'tok', 'res', now() + interval '7 days'), false, 'nor a channel that opens after disconnecting');
select is(pg_temp.revision(:b), :before_b::bigint, 'the other person is untouched');
select is((select count(*)::int from public.calendar_events where user_id = :b and deleted_at is null), 1, 'and keeps their events');
select results_eq('select access, channels, revoke from public.calendar_to_undo(10)',
  $$values ('secret-a2', '[{"channel_id": "ch2", "resource_id": "res1"}]'::jsonb, false)$$, 'the access is listed with its channel, not to revoke while the other person has the Google account');

-- The old choices are waiting.
select public.calendar_connected(:a, 'acc', 'google-1', 'a@gmail.com', 'secret-a3');
select public.calendar_store_list(:a, 'acc', '[
  {"id": "main", "google_id": "g-main", "name": "Main", "is_primary": 1},
  {"id": "work", "google_id": "g-work", "name": "Work", "is_primary": 0}]');
select results_eq(format('select id, deleted_at from public.calendars where user_id = %L order by id', :a),
  $$values ('main', null::timestamptz), ('work', null)$$, 'connecting again brings the same calendars back');
select results_eq(format('select id, is_on, mode, warning_minutes from public.calendar_choices where user_id = %L and id in (''main'', ''work'') order by id', :a),
  $$values ('main', 1, 'fullScreen', 15), ('work', 1, 'fullScreen', 5)$$, 'with their old choices');
select set_eq(format('select calendar_id from public.calendar_claim(10, %L)', :a), array['main', 'work'], 'and they are due');
select public.calendar_disconnect(:b, 'acc');
select is((select bool_or(revoke) from public.calendar_to_undo(10)), false, 'an access that the same person has again is not revoked either');
select public.calendar_disconnect(:a, 'acc');
select is((select bool_and(revoke) from public.calendar_to_undo(10)), true, 'when nobody has the Google account it is');

-- The list to undo goes round.
delete from private.calendar_undos;
insert into private.calendar_undos (access, google_id, created_at) values ('first', 'x', now() - interval '2 hours'), ('second', 'y', now() - interval '1 hour');
select is((select access from public.calendar_to_undo(1)), 'first', 'the oldest is undone first');
select is((select access from public.calendar_to_undo(1)), 'second', 'one that fails does not hold back the next');
delete from private.calendar_undos;

-- Deleting the account, as an old app does.
select public.calendar_connected(:a, 'acc', 'google-1', 'a@gmail.com', 'secret-a4');
select public.calendar_store_list(:a, 'acc', '[
  {"id": "main", "google_id": "g-main", "name": "Main", "is_primary": 1},
  {"id": "work", "google_id": "g-work", "name": "Work", "is_primary": 0}]');
select public.calendar_channel(:a, 'main', 'd1', 't', 'r1', now() + interval '7 days');
select public.calendar_channel(:a, 'work', 'd2', 't', 'r2', now() + interval '7 days');
select public.calendar_begin(:a, 'h3', 'v3', 'r');
select pg_temp.claim(:a, 'main') as claim \gset
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
set local role authenticated;
select lives_ok('select public.delete_account()', 'a person with calendars deletes their account');
reset role;
select is((select count(*)::int from private.calendar_access where user_id = :a) + (select count(*)::int from private.calendar_watches where user_id = :a)
  + (select count(*)::int from private.calendar_logins where user_id = :a), 0, 'the server keeps nothing of theirs');
select results_eq('select access, channels, revoke from public.calendar_to_undo(10)',
  $$values ('secret-a4', '[{"channel_id": "d1", "resource_id": "r1"}, {"channel_id": "d2", "resource_id": "r2"}]'::jsonb, true)$$, 'but the access to revoke, with its channels');
select hasnt_column('private', 'calendar_undos', 'user_id', 'which does not have the id of the person');
select ok(not exists (select 1 from private.calendar_undos u where u::text like '%aaaaaaaa-0000%'), 'in any column');
select is(public.calendar_store_events(:a, 'main', :'claim', jsonb_build_array(pg_temp.event('e1', 'back'))), false, 'a reading that was running stores nothing');
select is((select count(*)::int from public.accounts where user_id = :a), 0, 'and does not bring the account back');
-- The channels are readable whatever the order: they only go after their access.
select is((select array_agg(confrelid::regclass::text) from pg_constraint where conrelid = 'private.calendar_watches'::regclass and contype = 'f' and confdeltype = 'c'),
  array['private.calendar_access'], 'the channels go with their access, not with the person');

-- Every calendar gets its turn, though none of the readings ever ends.
insert into public.calendar_choices (user_id, id, updated_at, revision, is_on, mode)
select :b, 'c' || n, '2026-01-01T10:00:00Z', 1, 1, 'notification' from generate_series(1, 4) n;
select public.calendar_connected(:b, 'four', 'google-2', 'b@gmail.com', 'secret-4');
select public.calendar_store_list(:b, 'four', jsonb_agg(jsonb_build_object('id', 'c' || n, 'google_id', 'g' || n, 'name', 'n', 'is_primary', 0)))
from generate_series(1, 4) n;
update private.calendar_watches set due_at = now() - (5 - right(calendar_id, 1)::int) * interval '1 minute';
create temp table turns (tick int, calendars text[]) on commit drop;
do $$
begin
  for t in 1..4 loop
    insert into turns select t, array_agg(calendar_id order by calendar_id) from public.calendar_claim(2);
    -- 5 minutes pass.
    update private.calendar_watches set due_at = due_at - interval '5 minutes', claimed_until = claimed_until - interval '5 minutes';
  end loop;
end $$;
select results_eq('select tick, calendars from turns order by tick',
  $$values (1, array['c1', 'c2']), (2, array['c3', 'c4']), (3, array['c1', 'c2']), (4, array['c3', 'c4'])$$,
  'with fewer places than calendars, those that waited go before those whose reading was lost');

-- The wait of a lost reading counts from when it started.
delete from public.calendar_choices where user_id = :b and id in ('c2', 'c3');
delete from private.calendar_watches where calendar_id in ('c2', 'c3', 'c4');
update private.calendar_watches set claim = gen_random_uuid(), claimed_until = now(), due_at = now() - interval '1 hour', failures = 2;
select is((select count(*)::int from public.calendar_claim(10)), 0, 'the third time it is lost it is not claimed at once');
select results_eq('select failures, due_at, claim from private.calendar_watches',
  $$values (3, now() + interval '1 minute', null::uuid)$$, 'but 4 minutes after that reading started');
update private.calendar_watches set claim = gen_random_uuid(), claimed_until = now(), due_at = now() - interval '1 hour', failures = 20;
select is((select count(*)::int from public.calendar_claim(10)), 0, 'nor after many');
select is((select due_at from private.calendar_watches), now() + interval '27 minutes', 'and it never waits more than 30');
select public.calendar_channel(:b, 'c1', 'chb', 'tokb', 'resb', now() + interval '7 days');
select public.calendar_noticed('chb', 'tokb', 'resb');
select is((select count(*)::int from public.calendar_claim(10)), 1, 'a notice makes it due at once');
select public.calendar_noticed('chb', 'tokb', 'resb');
update private.calendar_watches set claimed_until = now();
select is((select count(*)::int from public.calendar_claim(10)), 1, 'also one that came during a reading that was lost');
select public.calendar_noticed('chb', 'tokb', 'resb');
select public.calendar_failed(:b, 'c1', (select claim from private.calendar_watches));
select is((select due_at from private.calendar_watches), now(), 'or that failed');
select public.calendar_failed(:b, 'c1', (select claim from public.calendar_claim(10)));
select is((select due_at from private.calendar_watches), now() + interval '30 minutes', 'but only once for each notice');

-- The call is only a hint: a push is stored though it fails.
create function pg_temp.fail() returns trigger language plpgsql as $$
begin
  raise exception 'cannot call % with %', new.url, new.headers;
end
$$;
create trigger fail before insert on net.http_request_queue for each row execute function pg_temp.fail();
select throws_ok($$select net.http_post('http://calendar.invalid/tick')$$, 'P0001', null, 'calls fail now');
select pg_temp.push_choice(:b, '{"id": "c1", "updated_at": "2026-01-02T10:00:00Z", "is_on": 0}');
-- The warning is expected.
set local client_min_messages = error;
set local role authenticated;
select lives_ok($$select public.push_changes(5, '{
  "tasks": [{"id": "t", "updated_at": "2026-01-03T10:00:00Z", "name": "kept", "type": "normal", "closing": "c", "messages": "[]", "steps": "[]"}],
  "calendar_choices": [{"id": "c1", "updated_at": "2026-01-03T10:00:00Z", "is_on": 1}]}')$$, 'a push that turns a calendar on does not fail with them');
reset role;
reset client_min_messages;
select is((select name from public.tasks where user_id = :b and id = 't'), 'kept', 'its tasks are stored');
select is((select is_on from public.calendar_choices where user_id = :b and id = 'c1'), 1, 'and its choice');
select is((select due_at from private.calendar_watches where calendar_id = 'c1'), now(), 'which is due for the next task');
create or replace function pg_temp.fail() returns trigger language plpgsql as 'begin return new; end';
delete from private.calendar_undos where google_id is null;

-- What the task cleans.
update private.calendar_undos set created_at = now() - interval '6 days 23 hours';
select private.clean_calendar();
select is((select count(*)::int from private.calendar_undos), 1, 'an undo is kept for 7 days');
update private.calendar_undos set created_at = now() - interval '7 days';
select private.clean_calendar();
select is((select count(*)::int from private.calendar_undos), 0, 'and no more');
select public.calendar_begin(:b, 'old', 'v', 'r');
update private.calendar_logins set created_at = now() - interval '10 minutes';
select public.calendar_begin(:b, 'new', 'v', 'r');
delete from public.calendar_events;
insert into public.calendar_events (user_id, id, updated_at, revision, calendar_id, all_day, starts_at, ends_at, first_day, last_day) values
  (:b, 'hours-old', now(), 1, 'main', 0, now() - interval '32 days', now() - interval '31 days', null, null),
  (:b, 'hours-kept', now(), 1, 'main', 0, now() - interval '32 days', now() - interval '29 days', null, null),
  (:b, 'instant-old', now(), 1, 'main', 0, now() - interval '31 days', null, null, null),
  (:b, 'days-old', now(), 1, 'main', 1, null, null, to_char(now() - interval '40 days', 'YYYY-MM-DD'), to_char(now() - interval '32 days', 'YYYY-MM-DD')),
  (:b, 'days-kept', now(), 1, 'main', 1, null, null, to_char(now() - interval '40 days', 'YYYY-MM-DD'), to_char(now() - interval '29 days', 'YYYY-MM-DD'));
select pg_temp.revision(:b) as before_b \gset
select private.clean_calendar();
select set_eq('select state_hash from private.calendar_logins', array['new'], 'expired logins are removed');
select set_eq('select id from public.calendar_events', array['hours-kept', 'days-kept'], 'and events that ended more than 30 days ago');
select is(pg_temp.revision(:b), :before_b::bigint, 'without a new revision: each device removes its own');

-- The two tasks of the database.
select results_eq($$select jobname, schedule, active from cron.job where jobname like 'calendar%' order by jobname$$,
  $$values ('calendar', '*/5 * * * *', true), ('calendar-clean', '*/5 * * * *', true)$$, 'one calls the server and the other cleans, every 5 minutes');
select command as call from cron.job where jobname = 'calendar' \gset
select command as clean from cron.job where jobname = 'calendar-clean' \gset
delete from net.http_request_queue;
select public.calendar_begin(:b, 'old', 'v', 'r');
update private.calendar_logins set created_at = now() - interval '10 minutes' where state_hash = 'old';
:clean;
select set_eq('select state_hash from private.calendar_logins', array['new'], 'one cleans');
select is(pg_temp.calls(), 0, 'without calling');
savepoint broken;
create or replace function private.clean_calendar() returns void language plpgsql as 'begin raise exception ''broken''; end';
:call;
select is(pg_temp.calls(), 1, 'the other calls the server once, also when the cleaning fails');
rollback to broken;

-- What pg_cron writes of each run. One that did not start has no times.
select jobid as job from cron.job where jobname = 'calendar' \gset
select jobid as clean_job from cron.job where jobname = 'calendar-clean' \gset
insert into cron.job_run_details (jobid, runid, username, status, start_time, end_time) values
  (:job, -9, current_user, 'failed', null, null),
  (:clean_job, -8, current_user, 'succeeded', now() - interval '7 days 1 minute', now() - interval '7 days 1 minute'),
  (0, -7, current_user, 'succeeded', now() - interval '9 days', now() - interval '9 days'),
  (:job, -6, current_user, 'succeeded', now() - interval '7 days 1 minute', now() - interval '7 days 1 minute'),
  (:job, -5, current_user, 'succeeded', now() - interval '6 days 23 hours', now() - interval '6 days 23 hours'),
  (:clean_job, -4, current_user, 'failed', null, null);
select private.clean_calendar();
select set_eq('select runid from cron.job_run_details where runid < 0', array[-7, -5, -4]::bigint[], 'the runs of both tasks are kept for 7 days, and those of others are left alone');

-- The accounts of a person, and whether a Google account is connected by anyone.
insert into auth.users (id, instance_id, aud, role, email)
values
  ('dddddddd-0000-0000-0000-00000000000d', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'd@example.com'),
  ('eeeeeeee-0000-0000-0000-00000000000e', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'e@example.com');
\set d '''dddddddd-0000-0000-0000-00000000000d''::uuid'
\set e '''eeeeeeee-0000-0000-0000-00000000000e''::uuid'
select public.calendar_connected(:d, 'one', 'google-7', 'd@gmail.com', 'secret-1');
select public.calendar_connected(:d, 'two', 'google-8', 'd2@gmail.com', 'secret-2');
select public.calendar_connected(:e, 'one', 'google-7', 'd@gmail.com', 'secret-3');
select set_eq($$select * from public.calendar_accounts_of('dddddddd-0000-0000-0000-00000000000d')$$,
  $$values ('one', 'secret-1'), ('two', 'secret-2')$$, 'the accounts are those of the person, with their access');
select public.calendar_access_lost(:d, 'two', 'secret-2');
select set_eq($$select account_id from public.calendar_accounts_of('dddddddd-0000-0000-0000-00000000000d')$$, array['one'],
  'without one that has to be connected again');
select ok(public.calendar_google_in_use('google-8'), 'which still uses its Google account');
select public.calendar_disconnect(:d, 'one');
select is_empty($$select * from public.calendar_accounts_of('dddddddd-0000-0000-0000-00000000000d')$$, 'nor one that was disconnected');
select ok(public.calendar_google_in_use('google-7'), 'a Google account is in use while another person has it');
select public.calendar_disconnect(:e, 'one');
select ok(not public.calendar_google_in_use('google-7'), 'and not after the last one leaves');

select * from finish();
rollback;
