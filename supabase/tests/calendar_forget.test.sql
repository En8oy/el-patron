begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(28);

-- What is removed keeps its row, which the other devices need to remove it too, but
-- not what it said: no name, no place and no address.

insert into auth.users (id, instance_id, aud, role, email)
values ('aaaaaaaa-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@example.com');
\set a '''aaaaaaaa-0000-0000-0000-00000000000a''::uuid'

create function pg_temp.revision() returns bigint language sql as $$
  select revision from public.accounts where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'
$$;
create function pg_temp.connect() returns void language sql as $$
  select public.calendar_connected('aaaaaaaa-0000-0000-0000-00000000000a', 'acc', 'google-1', 'ana@gmail.com', 'secret')
$$;
create function pg_temp.list(p_ids text[]) returns void language sql as $$
  select public.calendar_store_list('aaaaaaaa-0000-0000-0000-00000000000a', 'acc', jsonb_agg(jsonb_build_object(
    'id', id, 'google_id', 'g-' || id, 'name', 'Name of ' || id, 'is_primary', case when id = 'main' then 1 else 0 end)))
  from unnest(p_ids) id
$$;
-- Reads a calendar, whatever wait it had, and finds these events. One has hours, and one is of all day.
create function pg_temp.read(p_calendar text, p_ids text[]) returns boolean language plpgsql as $$
declare
  v_a constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  v_claim uuid;
begin
  update private.calendar_watches set due_at = now(), claim = null, claimed_until = null where user_id = v_a and calendar_id = p_calendar;
  select c.claim into v_claim from public.calendar_claim(100, v_a) c where c.calendar_id = p_calendar;
  return public.calendar_store_events(v_a, p_calendar, v_claim, (
    select jsonb_agg(jsonb_build_object('id', id, 'series_id', null, 'name', 'Name of ' || id, 'place', 'Place of ' || id) || case
      when id like '%day' then '{"all_day": 1, "first_day": "2100-01-01", "last_day": "2100-01-02"}'::jsonb
      else '{"all_day": 0, "starts_at": "2100-01-01T10:00:00Z", "ends_at": "2100-01-01T11:00:00Z"}' end)
    from unnest(p_ids) id));
end
$$;
create function pg_temp.choose(p_calendar text, p_on int, p_at timestamptz) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
  set local role authenticated;
  perform public.push_changes(5, jsonb_build_object('calendar_choices', jsonb_build_array(
    jsonb_build_object('id', p_calendar, 'updated_at', p_at, 'is_on', p_on, 'mode', 'notification'))));
  reset role;
end
$$;
-- What a device pulls that had everything until a revision.
create function pg_temp.pull(p_since bigint) returns jsonb language plpgsql as $$
declare
  v_rows jsonb;
begin
  perform set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-00000000000a","role":"authenticated"}', true);
  set local role authenticated;
  v_rows := public.pull_changes(5, p_since) -> 'rows';
  reset role;
  return v_rows;
end
$$;
-- The events, the calendars and the accounts, with whether each is deleted and what it says.
create function pg_temp.events() returns table (id text, deleted boolean, name text, place text, revision bigint) language sql as $$
  select id, deleted_at is not null, name, place, revision from public.calendar_events order by id
$$;
create function pg_temp.calendars() returns table (id text, deleted boolean, name text, revision bigint) language sql as $$
  select id, deleted_at is not null, name, revision from public.calendars order by id
$$;
create function pg_temp.accounts() returns table (id text, deleted boolean, email text, revision bigint) language sql as $$
  select id, deleted_at is not null, email, revision from public.calendar_accounts order by id
$$;

select pg_temp.connect();
select pg_temp.list(array['main', 'work']);
select pg_temp.choose('work', 1, '2026-01-01T10:00:00Z');
select pg_temp.read('main', array['m1', 'm2-day']);
select pg_temp.read('work', array['w1']);

-- An event that is gone.
select pg_temp.revision() as before \gset
select ok(pg_temp.read('main', array['m1']), 'an event is gone from Google');
select results_eq('select * from pg_temp.events()',
  format($$values ('m1', false, 'Name of m1', 'Place of m1', %1$s - 1::bigint), ('m2-day', true, null, null, %1$s + 1::bigint), ('w1', false, 'Name of w1', 'Place of w1', %1$s::bigint)$$, :before),
  'it says nothing any more, and the others stay');
select is((select jsonb_agg(jsonb_build_array(e -> 'id', e -> 'deleted_at' <> 'null', e -> 'name', e -> 'place', e -> 'all_day'))
    from jsonb_array_elements(pg_temp.pull(:before) -> 'calendar_events') e),
  '[["m2-day", true, null, null, 1]]'::jsonb, 'a device still learns that it was deleted');
select pg_temp.revision() as before \gset
select ok(pg_temp.read('main', array['m1', 'm2-day']), 'the event comes back');
select results_eq($$select * from pg_temp.events() where id = 'm2-day'$$,
  format($$values ('m2-day', false, 'Name of m2-day', 'Place of m2-day', %s + 1::bigint)$$, :before), 'with its name and its place, in a new revision');

-- A calendar that is turned off. Its choice was stored now, and the time does not move here.
update public.calendar_choices set updated_at = now() - interval '2 hours';
select pg_temp.revision() as before \gset
select pg_temp.choose('main', 0, '2100-01-01T10:00:00Z');
select results_eq('select * from pg_temp.events()',
  format($$values ('m1', true, null, null, %1$s + 1::bigint), ('m2-day', true, null, null, %1$s + 1::bigint), ('w1', false, 'Name of w1', 'Place of w1', %2$s::bigint)$$,
    :before, (select revision from public.calendar_events where id = 'w1')), 'the events of a calendar that is off say nothing');
select results_eq('select id, deleted, name from pg_temp.calendars()',
  $$values ('main', false, 'Name of main'), ('work', false, 'Name of work')$$, 'but it keeps its name, to be turned on again');
select is((select jsonb_agg(jsonb_build_array(e -> 'id', e -> 'deleted_at' <> 'null', e -> 'name', e -> 'place') order by e -> 'id')
    from jsonb_array_elements(pg_temp.pull(:before) -> 'calendar_events') e),
  '[["m1", true, null, null], ["m2-day", true, null, null]]'::jsonb, 'a device learns that its events were deleted');
update public.calendar_choices set updated_at = now() - interval '1 hour';
select pg_temp.choose('main', 1, '2100-01-01T10:00:00Z');
select pg_temp.revision() as before \gset
select ok(pg_temp.read('main', array['m1', 'm2-day']), 'it is turned on again');
select results_eq($$select * from pg_temp.events() where id like 'm%'$$,
  format($$values ('m1', false, 'Name of m1', 'Place of m1', %1$s + 1::bigint), ('m2-day', false, 'Name of m2-day', 'Place of m2-day', %1$s + 1::bigint)$$, :before),
  'and its events say everything again, in a new revision');

-- A calendar that leaves the list.
select pg_temp.revision() as before \gset
select pg_temp.list(array['main']);
select results_eq('select * from pg_temp.calendars()',
  format($$values ('main', false, 'Name of main', %s::bigint), ('work', true, '', %s + 1::bigint)$$, (select revision from public.calendars where id = 'main'), :before),
  'a calendar that leaves the list has no name');
select results_eq($$select * from pg_temp.events() where id = 'w1'$$,
  format($$values ('w1', true, null::text, null::text, %s + 1::bigint)$$, :before), 'nor do its events');
select is(pg_temp.pull(:before) #> '{calendars,0}' ->> 'name', '', 'a device pulls it without its name');
select isnt(pg_temp.pull(:before) #> '{calendars,0}' ->> 'deleted_at', null, 'and learns that it was deleted');
select pg_temp.list(array['main', 'work']);
select results_eq($$select * from pg_temp.calendars() where id = 'work'$$,
  format($$values ('work', false, 'Name of work', %s + 2::bigint)$$, :before), 'when it returns it has its name, in a new revision');
select ok(pg_temp.read('work', array['w1']), 'and it is read');
select results_eq($$select * from pg_temp.events() where id = 'w1'$$,
  format($$values ('w1', false, 'Name of w1', 'Place of w1', %s + 3::bigint)$$, :before), 'so its events are there too');

-- An account that is disconnected, with one calendar off and an event that ended before the window.
update public.calendar_choices set updated_at = now() - interval '1 hour';
select pg_temp.choose('work', 0, '2100-01-01T10:00:00Z');
insert into public.calendar_events (user_id, id, updated_at, revision, calendar_id, name, place, all_day, starts_at, ends_at)
values (:a, 'm0', now(), 1, 'main', 'Name of m0', 'Place of m0', 0, now() - interval '9 days', now() - interval '8 days');
select pg_temp.revision() as before \gset
select public.calendar_disconnect(:a, 'acc');
select results_eq('select * from pg_temp.accounts()', format($$values ('acc', true, '', %s + 1::bigint)$$, :before), 'an account that is disconnected has no address');
select results_eq('select * from pg_temp.calendars()',
  format($$values ('main', true, '', %1$s + 1::bigint), ('work', true, '', %1$s + 1::bigint)$$, :before), 'its calendars have no name, also one that was off');
select results_eq('select id, deleted, name, place from pg_temp.events()',
  $$values ('m0', true, null::text, null::text), ('m1', true, null, null), ('m2-day', true, null, null), ('w1', true, null, null)$$,
  'and its events say nothing, also one that had ended');
select is((select count(*)::int from jsonb_path_query(pg_temp.pull(:before), '$.*[*].deleted_at ? (@ != null)')), 6, 'a device learns that all of it was deleted');
select ok(pg_temp.pull(0)::text !~ '(Name|Place) of|gmail', 'and even a new one pulls nothing of what they said');
select ok(not exists (select 1 from public.calendar_accounts t where t::text ~ 'gmail')
  and not exists (select 1 from public.calendars t where t::text ~ 'Name of')
  and not exists (select 1 from public.calendar_events t where t::text ~ '(Name|Place) of'), 'nor does the server keep it');

-- And connected again.
select pg_temp.revision() as before \gset
select pg_temp.connect();
select results_eq('select * from pg_temp.accounts()', format($$values ('acc', false, 'ana@gmail.com', %s + 1::bigint)$$, :before), 'connecting again brings the address back, in a new revision');
select pg_temp.list(array['main', 'work']);
select results_eq('select * from pg_temp.calendars()',
  format($$values ('main', false, 'Name of main', %1$s + 2::bigint), ('work', false, 'Name of work', %1$s + 2::bigint)$$, :before), 'then the names of the calendars');
select ok(pg_temp.read('main', array['m1', 'm2-day']), 'the one that was on is read');
select results_eq($$select * from pg_temp.events() where not deleted$$,
  format($$values ('m1', false, 'Name of m1', 'Place of m1', %1$s + 3::bigint), ('m2-day', false, 'Name of m2-day', 'Place of m2-day', %1$s + 3::bigint)$$, :before),
  'and its events say everything again');
select is((select count(*)::int from jsonb_array_elements(pg_temp.pull(:before) -> 'calendar_events') e where e ->> 'name' = 'Name of ' || (e ->> 'id')), 2,
  'which a device pulls');

select * from finish();
rollback;
