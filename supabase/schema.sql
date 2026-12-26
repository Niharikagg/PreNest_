-- =============================================================================
-- PreNest Supabase Schema, Row-Level Security (RLS), RPCs & Storage Policies
-- =============================================================================
-- Copy and paste this entire script into the Supabase SQL Editor and run it.
-- No secrets or API keys are stored in this file.
-- =============================================================================

-- Enable pgcrypto for gen_random_uuid() if not already enabled.
create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- Utility: Auto-maintain updated_at timestamps
-- -----------------------------------------------------------------------------
create or replace function public.handle_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 1. profiles
-- -----------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('mother', 'father')),
  display_name text not null default '',
  preferred_lang text not null default 'en',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists set_profiles_updated_at on public.profiles;
create trigger set_profiles_updated_at
  before update on public.profiles
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 2. couples
-- -----------------------------------------------------------------------------
create table if not exists public.couples (
  id uuid primary key default gen_random_uuid(),
  mother_id uuid not null references auth.users(id) on delete cascade,
  father_id uuid references auth.users(id) on delete set null,
  invite_code text not null unique check (char_length(invite_code) = 6 and invite_code = upper(invite_code)),
  invite_active boolean not null default true,
  mother_name text not null default '',
  active_stage text not null default 'plan',
  active_mode text not null default 'planningPregnancy',
  irregular_cycle_mode boolean not null default true,
  average_cycle_length integer not null default 28 check (average_cycle_length between 21 and 60),
  due_date date,
  lmp_date date,
  milestone_note text,
  shared_reminder_ids text[] not null default '{}',
  shared_smart_hint jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_couples_mother_id on public.couples(mother_id);
create index if not exists idx_couples_father_id on public.couples(father_id);
create index if not exists idx_couples_invite_code on public.couples(invite_code);

drop trigger if exists set_couples_updated_at on public.couples;
create trigger set_couples_updated_at
  before update on public.couples
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 3. onboarding_answers (strictly private per user)
-- -----------------------------------------------------------------------------
create table if not exists public.onboarding_answers (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  couple_id uuid references public.couples(id) on delete set null,
  role text not null check (role in ('mother', 'father')),
  mode text not null,
  question_id text not null,
  data_tag text not null default '',
  option_id text not null,
  is_private boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, mode, question_id)
);

create index if not exists idx_onboarding_answers_user_id on public.onboarding_answers(user_id);

drop trigger if exists set_onboarding_answers_updated_at on public.onboarding_answers;
create trigger set_onboarding_answers_updated_at
  before update on public.onboarding_answers
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 4. period_entries (Mother-owned, readable by paired Father)
-- -----------------------------------------------------------------------------
create table if not exists public.period_entries (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  entry_key text,
  start_date date not null,
  end_date date,
  excluded_dates date[] not null default '{}',
  flow_intensity text not null default 'Medium',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (couple_id, owner_id, start_date)
);

create index if not exists idx_period_entries_couple_id on public.period_entries(couple_id);

drop trigger if exists set_period_entries_updated_at on public.period_entries;
create trigger set_period_entries_updated_at
  before update on public.period_entries
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 5. vitals_logs
-- -----------------------------------------------------------------------------
create table if not exists public.vitals_logs (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  systolic integer,
  diastolic integer,
  weight_kg numeric(5, 2),
  logged_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_vitals_logs_couple_id on public.vitals_logs(couple_id);

drop trigger if exists set_vitals_logs_updated_at on public.vitals_logs;
create trigger set_vitals_logs_updated_at
  before update on public.vitals_logs
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 6. medicine_reminders
-- -----------------------------------------------------------------------------
create table if not exists public.medicine_reminders (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  schedule text not null default '',
  is_shared boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_medicine_reminders_couple_id on public.medicine_reminders(couple_id);

drop trigger if exists set_medicine_reminders_updated_at on public.medicine_reminders;
create trigger set_medicine_reminders_updated_at
  before update on public.medicine_reminders
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 7. verified_lab_results
-- -----------------------------------------------------------------------------
create table if not exists public.verified_lab_results (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  test_name text not null,
  value double precision not null,
  unit text not null default '',
  ref_low double precision,
  ref_high double precision,
  confidence double precision,
  lab_name text,
  stage text,
  report_date date,
  storage_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_verified_lab_results_couple_id on public.verified_lab_results(couple_id);

drop trigger if exists set_verified_lab_results_updated_at on public.verified_lab_results;
create trigger set_verified_lab_results_updated_at
  before update on public.verified_lab_results
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 8. partner_hints
-- -----------------------------------------------------------------------------
create table if not exists public.partner_hints (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  message text not null,
  is_opted_in boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_partner_hints_couple_id on public.partner_hints(couple_id);

drop trigger if exists set_partner_hints_updated_at on public.partner_hints;
create trigger set_partner_hints_updated_at
  before update on public.partner_hints
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 9. vault_items (private to owner unless is_shared = true)
-- -----------------------------------------------------------------------------
create table if not exists public.vault_items (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  category text not null,
  title text not null,
  storage_path text not null default '',
  mime_type text not null default 'application/octet-stream',
  is_shared boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_vault_items_couple_id on public.vault_items(couple_id);

drop trigger if exists set_vault_items_updated_at on public.vault_items;
create trigger set_vault_items_updated_at
  before update on public.vault_items
  for each row execute function public.handle_updated_at();

-- -----------------------------------------------------------------------------
-- 10. advisor_messages (STRICTLY private per user_id)
-- -----------------------------------------------------------------------------
create table if not exists public.advisor_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('mother', 'father')),
  is_user boolean not null,
  text text not null,
  stage text not null default 'plan',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_advisor_messages_user_id on public.advisor_messages(user_id);

drop trigger if exists set_advisor_messages_updated_at on public.advisor_messages;
create trigger set_advisor_messages_updated_at
  before update on public.advisor_messages
  for each row execute function public.handle_updated_at();

-- =============================================================================
-- Helper function: Check if current user belongs to a couple
-- =============================================================================
create or replace function public.is_couple_member(target_couple_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.couples c
    where c.id = target_couple_id
      and (c.mother_id = auth.uid() or c.father_id = auth.uid())
  );
$$;

-- =============================================================================
-- RPC: join_couple_by_code(code text)
-- Validates invite_active = true, binds father_id = auth.uid(), and returns
-- the paired couple row for Father's live sync session.
-- =============================================================================
create or replace function public.join_couple_by_code(code text)
returns public.couples
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_code text := upper(trim(coalesce(code, '')));
  matched public.couples;
begin
  if auth.uid() is null then
    raise exception 'Authentication required to pair with a code.';
  end if;

  if char_length(clean_code) <> 6 then
    raise exception 'Pairing code must be exactly 6 characters.';
  end if;

  select *
  into matched
  from public.couples
  where invite_code = clean_code
    and invite_active = true
  limit 1;

  if matched.id is null then
    raise exception 'No active pairing code found for %.', clean_code;
  end if;

  if matched.mother_id = auth.uid() then
    -- Mother calling with her own code returns her existing row.
    return matched;
  end if;

  if matched.father_id is not null and matched.father_id <> auth.uid() then
    raise exception 'This pairing code is already linked to another partner device.';
  end if;

  update public.couples
  set father_id = auth.uid(),
      updated_at = now()
  where id = matched.id
  returning * into matched;

  return matched;
end;
$$;

grant execute on function public.join_couple_by_code(text) to authenticated;

-- =============================================================================
-- Enable Row-Level Security (RLS) on EVERY table
-- =============================================================================
alter table public.profiles enable row level security;
alter table public.couples enable row level security;
alter table public.onboarding_answers enable row level security;
alter table public.period_entries enable row level security;
alter table public.vitals_logs enable row level security;
alter table public.medicine_reminders enable row level security;
alter table public.verified_lab_results enable row level security;
alter table public.partner_hints enable row level security;
alter table public.vault_items enable row level security;
alter table public.advisor_messages enable row level security;

-- -----------------------------------------------------------------------------
-- RLS: profiles
-- -----------------------------------------------------------------------------
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update using (auth.uid() = id) with check (auth.uid() = id);

-- -----------------------------------------------------------------------------
-- RLS: couples
-- -----------------------------------------------------------------------------
drop policy if exists "couples_select_member" on public.couples;
create policy "couples_select_member" on public.couples
  for select using (auth.uid() = mother_id or auth.uid() = father_id);

drop policy if exists "couples_insert_mother" on public.couples;
create policy "couples_insert_mother" on public.couples
  for insert with check (auth.uid() = mother_id);

drop policy if exists "couples_update_mother" on public.couples;
create policy "couples_update_mother" on public.couples
  for update using (auth.uid() = mother_id) with check (auth.uid() = mother_id);

-- -----------------------------------------------------------------------------
-- RLS: onboarding_answers (strictly private per user_id)
-- -----------------------------------------------------------------------------
drop policy if exists "onboarding_answers_select_own" on public.onboarding_answers;
create policy "onboarding_answers_select_own" on public.onboarding_answers
  for select using (auth.uid() = user_id);

drop policy if exists "onboarding_answers_insert_own" on public.onboarding_answers;
create policy "onboarding_answers_insert_own" on public.onboarding_answers
  for insert with check (auth.uid() = user_id);

drop policy if exists "onboarding_answers_update_own" on public.onboarding_answers;
create policy "onboarding_answers_update_own" on public.onboarding_answers
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- -----------------------------------------------------------------------------
-- RLS: period_entries (Mother owns writes; paired couple reads)
-- -----------------------------------------------------------------------------
drop policy if exists "period_entries_select_couple" on public.period_entries;
create policy "period_entries_select_couple" on public.period_entries
  for select using (public.is_couple_member(couple_id));

drop policy if exists "period_entries_insert_mother" on public.period_entries;
create policy "period_entries_insert_mother" on public.period_entries
  for insert with check (
    auth.uid() = owner_id
    and exists (
      select 1 from public.couples c
      where c.id = couple_id and c.mother_id = auth.uid()
    )
  );

drop policy if exists "period_entries_update_mother" on public.period_entries;
create policy "period_entries_update_mother" on public.period_entries
  for update using (auth.uid() = owner_id) with check (auth.uid() = owner_id);

drop policy if exists "period_entries_delete_mother" on public.period_entries;
create policy "period_entries_delete_mother" on public.period_entries
  for delete using (auth.uid() = owner_id);

-- -----------------------------------------------------------------------------
-- RLS: vitals_logs
-- -----------------------------------------------------------------------------
drop policy if exists "vitals_logs_select_couple" on public.vitals_logs;
create policy "vitals_logs_select_couple" on public.vitals_logs
  for select using (public.is_couple_member(couple_id));

drop policy if exists "vitals_logs_insert_owner" on public.vitals_logs;
create policy "vitals_logs_insert_owner" on public.vitals_logs
  for insert with check (auth.uid() = owner_id and public.is_couple_member(couple_id));

drop policy if exists "vitals_logs_update_owner" on public.vitals_logs;
create policy "vitals_logs_update_owner" on public.vitals_logs
  for update using (auth.uid() = owner_id) with check (auth.uid() = owner_id);

drop policy if exists "vitals_logs_delete_owner" on public.vitals_logs;
create policy "vitals_logs_delete_owner" on public.vitals_logs
  for delete using (auth.uid() = owner_id);

-- -----------------------------------------------------------------------------
-- RLS: medicine_reminders
-- -----------------------------------------------------------------------------
drop policy if exists "medicine_reminders_select_couple" on public.medicine_reminders;
create policy "medicine_reminders_select_couple" on public.medicine_reminders
  for select using (public.is_couple_member(couple_id));

drop policy if exists "medicine_reminders_insert_owner" on public.medicine_reminders;
create policy "medicine_reminders_insert_owner" on public.medicine_reminders
  for insert with check (auth.uid() = owner_id and public.is_couple_member(couple_id));

drop policy if exists "medicine_reminders_update_owner" on public.medicine_reminders;
create policy "medicine_reminders_update_owner" on public.medicine_reminders
  for update using (auth.uid() = owner_id) with check (auth.uid() = owner_id);

drop policy if exists "medicine_reminders_delete_owner" on public.medicine_reminders;
create policy "medicine_reminders_delete_owner" on public.medicine_reminders
  for delete using (auth.uid() = owner_id);

-- -----------------------------------------------------------------------------
-- RLS: verified_lab_results
-- -----------------------------------------------------------------------------
drop policy if exists "verified_lab_results_select_couple" on public.verified_lab_results;
create policy "verified_lab_results_select_couple" on public.verified_lab_results
  for select using (public.is_couple_member(couple_id));

drop policy if exists "verified_lab_results_insert_owner" on public.verified_lab_results;
create policy "verified_lab_results_insert_owner" on public.verified_lab_results
  for insert with check (auth.uid() = owner_id and public.is_couple_member(couple_id));

drop policy if exists "verified_lab_results_update_owner" on public.verified_lab_results;
create policy "verified_lab_results_update_owner" on public.verified_lab_results
  for update using (auth.uid() = owner_id) with check (auth.uid() = owner_id);

drop policy if exists "verified_lab_results_delete_owner" on public.verified_lab_results;
create policy "verified_lab_results_delete_owner" on public.verified_lab_results
  for delete using (auth.uid() = owner_id);

-- -----------------------------------------------------------------------------
-- RLS: partner_hints
-- -----------------------------------------------------------------------------
drop policy if exists "partner_hints_select_couple" on public.partner_hints;
create policy "partner_hints_select_couple" on public.partner_hints
  for select using (
    auth.uid() = sender_id
    or (is_opted_in = true and public.is_couple_member(couple_id))
  );

drop policy if exists "partner_hints_insert_sender" on public.partner_hints;
create policy "partner_hints_insert_sender" on public.partner_hints
  for insert with check (auth.uid() = sender_id and public.is_couple_member(couple_id));

drop policy if exists "partner_hints_update_sender" on public.partner_hints;
create policy "partner_hints_update_sender" on public.partner_hints
  for update using (auth.uid() = sender_id) with check (auth.uid() = sender_id);

drop policy if exists "partner_hints_delete_sender" on public.partner_hints;
create policy "partner_hints_delete_sender" on public.partner_hints
  for delete using (auth.uid() = sender_id);

-- -----------------------------------------------------------------------------
-- RLS: vault_items (private to owner unless is_shared = true)
-- -----------------------------------------------------------------------------
drop policy if exists "vault_items_select_owner_or_shared" on public.vault_items;
create policy "vault_items_select_owner_or_shared" on public.vault_items
  for select using (
    auth.uid() = owner_id
    or (is_shared = true and public.is_couple_member(couple_id))
  );

drop policy if exists "vault_items_insert_owner" on public.vault_items;
create policy "vault_items_insert_owner" on public.vault_items
  for insert with check (auth.uid() = owner_id and public.is_couple_member(couple_id));

drop policy if exists "vault_items_update_owner" on public.vault_items;
create policy "vault_items_update_owner" on public.vault_items
  for update using (auth.uid() = owner_id) with check (auth.uid() = owner_id);

drop policy if exists "vault_items_delete_owner" on public.vault_items;
create policy "vault_items_delete_owner" on public.vault_items
  for delete using (auth.uid() = owner_id);

-- -----------------------------------------------------------------------------
-- RLS: advisor_messages (STRICTLY private per user_id)
-- -----------------------------------------------------------------------------
drop policy if exists "advisor_messages_select_own" on public.advisor_messages;
create policy "advisor_messages_select_own" on public.advisor_messages
  for select using (auth.uid() = user_id);

drop policy if exists "advisor_messages_insert_own" on public.advisor_messages;
create policy "advisor_messages_insert_own" on public.advisor_messages
  for insert with check (auth.uid() = user_id);

drop policy if exists "advisor_messages_delete_own" on public.advisor_messages;
create policy "advisor_messages_delete_own" on public.advisor_messages
  for delete using (auth.uid() = user_id);

-- =============================================================================
-- Realtime Publication (for live Mother -> Father sync)
-- =============================================================================
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'couples'
  ) then
    alter publication supabase_realtime add table public.couples;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'period_entries'
  ) then
    alter publication supabase_realtime add table public.period_entries;
  end if;
end $$;

-- =============================================================================
-- Storage Buckets & Policies (private buckets scoped to couple_id folder path)
-- Expected object path format: <couple_id>/<filename>
-- =============================================================================
insert into storage.buckets (id, name, public)
values ('lab-reports', 'lab-reports', false)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('media-vault', 'media-vault', false)
on conflict (id) do nothing;

-- lab-reports: couple members can read/upload/delete files under their couple_id folder
drop policy if exists "lab_reports_select_couple" on storage.objects;
create policy "lab_reports_select_couple" on storage.objects
  for select using (
    bucket_id = 'lab-reports'
    and exists (
      select 1 from public.couples c
      where c.id::text = (storage.foldername(name))[1]
        and (c.mother_id = auth.uid() or c.father_id = auth.uid())
    )
  );

drop policy if exists "lab_reports_insert_couple" on storage.objects;
create policy "lab_reports_insert_couple" on storage.objects
  for insert with check (
    bucket_id = 'lab-reports'
    and exists (
      select 1 from public.couples c
      where c.id::text = (storage.foldername(name))[1]
        and (c.mother_id = auth.uid() or c.father_id = auth.uid())
    )
  );

drop policy if exists "lab_reports_delete_couple" on storage.objects;
create policy "lab_reports_delete_couple" on storage.objects
  for delete using (
    bucket_id = 'lab-reports'
    and exists (
      select 1 from public.couples c
      where c.id::text = (storage.foldername(name))[1]
        and (c.mother_id = auth.uid() or c.father_id = auth.uid())
    )
  );

-- media-vault: couple members can read/upload/delete files under their couple_id folder
drop policy if exists "media_vault_select_couple" on storage.objects;
create policy "media_vault_select_couple" on storage.objects
  for select using (
    bucket_id = 'media-vault'
    and exists (
      select 1 from public.couples c
      where c.id::text = (storage.foldername(name))[1]
        and (c.mother_id = auth.uid() or c.father_id = auth.uid())
    )
  );

drop policy if exists "media_vault_insert_couple" on storage.objects;
create policy "media_vault_insert_couple" on storage.objects
  for insert with check (
    bucket_id = 'media-vault'
    and exists (
      select 1 from public.couples c
      where c.id::text = (storage.foldername(name))[1]
        and (c.mother_id = auth.uid() or c.father_id = auth.uid())
    )
  );

drop policy if exists "media_vault_delete_couple" on storage.objects;
create policy "media_vault_delete_couple" on storage.objects
  for delete using (
    bucket_id = 'media-vault'
    and exists (
      select 1 from public.couples c
      where c.id::text = (storage.foldername(name))[1]
        and (c.mother_id = auth.uid() or c.father_id = auth.uid())
    )
  );
