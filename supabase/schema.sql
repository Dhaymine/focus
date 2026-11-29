-- FOCUS cloud sync schema. Run once in the Supabase SQL editor.
-- Every row belongs to a user; row level security keeps rows private.

create table if not exists public.categories (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null,
  name text not null,
  color_value bigint not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  primary key (user_id, id)
);

create table if not exists public.tasks (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null,
  title text not null,
  description text not null default '',
  priority integer not null default 1,
  category_id text,
  deadline timestamptz,
  reminder_at timestamptz,
  estimated_minutes integer,
  actual_seconds integer not null default 0,
  is_completed boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  subtasks jsonb not null default '[]'::jsonb,
  primary key (user_id, id)
);

create table if not exists public.countdowns (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null,
  title text not null,
  target_at timestamptz not null,
  color_value bigint not null default 4286471423,
  importance integer not null default 1,
  is_favorite boolean not null default false,
  notify_enabled boolean not null default true,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  primary key (user_id, id)
);

create table if not exists public.timer_sessions (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null,
  type text not null,
  start_ms bigint not null,
  end_ms bigint not null,
  planned_ms bigint not null,
  actual_ms bigint not null,
  completed boolean not null,
  task_id text,
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists categories_updated_idx on public.categories (user_id, updated_at);
create index if not exists tasks_updated_idx on public.tasks (user_id, updated_at);
create index if not exists countdowns_updated_idx on public.countdowns (user_id, updated_at);
create index if not exists sessions_created_idx on public.timer_sessions (user_id, created_at);

-- Row level security: each user sees and changes only their own rows.
alter table public.categories enable row level security;
alter table public.tasks enable row level security;
alter table public.countdowns enable row level security;
alter table public.timer_sessions enable row level security;

drop policy if exists "own rows" on public.categories;
create policy "own rows" on public.categories for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "own rows" on public.tasks;
create policy "own rows" on public.tasks for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "own rows" on public.countdowns;
create policy "own rows" on public.countdowns for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "own rows" on public.timer_sessions;
create policy "own rows" on public.timer_sessions for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Conflict guard: an update older than the stored row is silently ignored.
create or replace function public.focus_keep_newer() returns trigger
language plpgsql as $$
begin
  if new.updated_at < old.updated_at then
    return null;
  end if;
  return new;
end;
$$;

drop trigger if exists categories_keep_newer on public.categories;
create trigger categories_keep_newer before update on public.categories
  for each row execute function public.focus_keep_newer();

drop trigger if exists tasks_keep_newer on public.tasks;
create trigger tasks_keep_newer before update on public.tasks
  for each row execute function public.focus_keep_newer();

drop trigger if exists countdowns_keep_newer on public.countdowns;
create trigger countdowns_keep_newer before update on public.countdowns
  for each row execute function public.focus_keep_newer();
