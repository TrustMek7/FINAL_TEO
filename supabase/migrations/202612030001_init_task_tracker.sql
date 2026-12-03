-- Horas & Tareas: student-owned task list and per-task time entries.
create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 120),
  course text not null check (char_length(trim(course)) between 1 and 80),
  notes text,
  due_date date,
  status text not null default 'pending' check (status in ('pending', 'completed')),
  estimated_minutes integer check (estimated_minutes is null or estimated_minutes >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.task_time_entries (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.tasks (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  minutes integer not null check (minutes between 1 and 1440),
  note text,
  logged_at timestamptz not null default now()
);

create index if not exists tasks_user_status_due_idx
  on public.tasks (user_id, status, due_date);
create index if not exists task_time_entries_user_task_idx
  on public.task_time_entries (user_id, task_id, logged_at desc);

alter table public.tasks enable row level security;
alter table public.task_time_entries enable row level security;

grant select, insert, update, delete on public.tasks to authenticated;
grant select, insert, update, delete on public.task_time_entries to authenticated;

drop policy if exists "Users manage their own tasks" on public.tasks;
create policy "Users manage their own tasks"
  on public.tasks for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "Users read their own time entries" on public.task_time_entries;
create policy "Users read their own time entries"
  on public.task_time_entries for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users add time to their own tasks" on public.task_time_entries;
create policy "Users add time to their own tasks"
  on public.task_time_entries for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.tasks
      where tasks.id = task_time_entries.task_id
        and tasks.user_id = (select auth.uid())
    )
  );

drop policy if exists "Users edit time entries for their own tasks" on public.task_time_entries;
create policy "Users edit time entries for their own tasks"
  on public.task_time_entries for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.tasks
      where tasks.id = task_time_entries.task_id
        and tasks.user_id = (select auth.uid())
    )
  );

drop policy if exists "Users delete time entries for their own tasks" on public.task_time_entries;
create policy "Users delete time entries for their own tasks"
  on public.task_time_entries for delete to authenticated
  using (user_id = (select auth.uid()));

create or replace function public.set_task_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_tasks_updated_at on public.tasks;
create trigger set_tasks_updated_at
  before update on public.tasks
  for each row execute function public.set_task_updated_at();
