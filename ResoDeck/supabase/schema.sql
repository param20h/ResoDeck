create table if not exists public.trackable_items (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  title text not null,
  category text not null,
  streak int not null default 0,
  recurrence_rule text not null default 'daily',
  is_done_today boolean not null default false,
  focus_minutes_total int not null default 0,
  completion_dates text not null default '',
  target_note text not null default '',
  snoozed_until timestamptz,
  reminder_at timestamptz,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.expenses (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  amount numeric(12,2) not null,
  merchant text not null,
  category text not null default 'Other',
  source text not null default 'manual',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.challenge_briefs (
  user_id uuid primary key references auth.users(id) on delete cascade default auth.uid(),
  title text not null default 'BYOA Sprint',
  constraint_note text not null default 'Offline-first',
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

alter table public.trackable_items
  add column if not exists deleted_at timestamptz,
  add column if not exists recurrence_rule text not null default 'daily',
  add column if not exists focus_minutes_total int not null default 0,
  add column if not exists completion_dates text not null default '';
alter table public.expenses
  add column if not exists updated_at timestamptz not null default now(),
  add column if not exists deleted_at timestamptz;
alter table public.challenge_briefs
  add column if not exists deleted_at timestamptz;

alter table public.trackable_items enable row level security;
alter table public.expenses enable row level security;
alter table public.challenge_briefs enable row level security;

grant select, insert, update, delete
  on table public.trackable_items, public.expenses, public.challenge_briefs
  to authenticated;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'trackable_items' and policyname = 'owner_items'
  ) then
    create policy owner_items on public.trackable_items
      for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'expenses' and policyname = 'owner_expenses'
  ) then
    create policy owner_expenses on public.expenses
      for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'challenge_briefs' and policyname = 'owner_challenge'
  ) then
    create policy owner_challenge on public.challenge_briefs
      for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
  end if;
end
$$;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'trackable_items'
  ) then
    alter publication supabase_realtime add table public.trackable_items;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'expenses'
  ) then
    alter publication supabase_realtime add table public.expenses;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'challenge_briefs'
  ) then
    alter publication supabase_realtime add table public.challenge_briefs;
  end if;
end
$$;
