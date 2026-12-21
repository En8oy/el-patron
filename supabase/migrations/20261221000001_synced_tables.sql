-- The server side of the sync: one table for each synced local table, owned by
-- an account. Rows are only read by their owner; every write goes through
-- functions that are added later.

create table public.accounts (
  user_id uuid primary key references auth.users on delete cascade,
  revision bigint not null default 0
);

create table public.tasks (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  name text not null,
  type text not null,
  closing text not null,
  goal text check (goal is null or goal is json),
  messages text not null check (messages is json),
  steps text not null check (steps is json),
  usual_schedule_id text,
  supervision text check (supervision is null or supervision is json),
  primary key (user_id, id)
);
create index tasks_user_id_revision_idx on public.tasks (user_id, revision);

create table public.schedules (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  weekdays integer not null,
  frequency text not null check (frequency is json),
  reminder_minutes integer,
  primary key (user_id, id)
);
create index schedules_user_id_revision_idx on public.schedules (user_id, revision);

create table public.routines (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  name text not null,
  primary key (user_id, id)
);
create index routines_user_id_revision_idx on public.routines (user_id, revision);

create table public.routine_entries (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  routine_id text not null,
  task_id text not null,
  block_entry_id text,
  own_schedule_id text,
  position integer not null,
  primary key (user_id, id)
);
create index routine_entries_user_id_revision_idx on public.routine_entries (user_id, revision);

create table public.activations (
  user_id uuid not null references auth.users on delete cascade,
  id text not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  revision bigint not null,
  routine_id text,
  started_at timestamptz not null,
  until text,
  primary key (user_id, id)
);
create index activations_user_id_revision_idx on public.activations (user_id, revision);

alter table public.accounts enable row level security;
alter table public.tasks enable row level security;
alter table public.schedules enable row level security;
alter table public.routines enable row level security;
alter table public.routine_entries enable row level security;
alter table public.activations enable row level security;

revoke all on public.accounts from anon, authenticated;
grant select on public.accounts to authenticated;
revoke all on public.tasks from anon, authenticated;
grant select on public.tasks to authenticated;
revoke all on public.schedules from anon, authenticated;
grant select on public.schedules to authenticated;
revoke all on public.routines from anon, authenticated;
grant select on public.routines to authenticated;
revoke all on public.routine_entries from anon, authenticated;
grant select on public.routine_entries to authenticated;
revoke all on public.activations from anon, authenticated;
grant select on public.activations to authenticated;

create policy "accounts: owner reads" on public.accounts
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "tasks: owner reads" on public.tasks
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "schedules: owner reads" on public.schedules
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "routines: owner reads" on public.routines
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "routine_entries: owner reads" on public.routine_entries
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy "activations: owner reads" on public.activations
  for select to authenticated
  using (user_id = (select auth.uid()));
