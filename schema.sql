-- ============================================================
-- نظام عيادة الغمري - قاعدة البيانات (Supabase / PostgreSQL)
-- الصق الملف ده كله مرة واحدة في SQL Editor واضغط Run
-- ============================================================

-- ---------- الجداول ----------

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text,
  role text not null default 'assistant' check (role in ('doctor', 'assistant')),
  created_at timestamptz not null default now()
);

create table if not exists public.patients (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  age int,
  created_at timestamptz not null default now()
);

create table if not exists public.cases (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.patients (id) on delete cascade,
  date date not null,
  procedure text,
  account numeric not null default 0,
  paid numeric not null default 0,
  kind text not null default 'new' check (kind in ('new', 'followup')),
  created_at timestamptz not null default now()
);

create table if not exists public.case_photos (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.cases (id) on delete cascade,
  path text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  date date not null,
  item text,
  amount numeric not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.appointments (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.patients (id) on delete cascade,
  date date not null,
  time text,
  kind text not null default 'booking' check (kind in ('booking', 'followup')),
  done boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.ortho_cases (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.patients (id) on delete cascade,
  start_date date not null,
  total_price numeric not null default 0,
  down_payment numeric not null default 0,
  monthly numeric not null default 0,
  notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.ortho_payments (
  id uuid primary key default gen_random_uuid(),
  ortho_case_id uuid not null references public.ortho_cases (id) on delete cascade,
  date date not null,
  amount numeric not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.ortho_visits (
  id uuid primary key default gen_random_uuid(),
  ortho_case_id uuid not null references public.ortho_cases (id) on delete cascade,
  date date not null,
  note text,
  created_at timestamptz not null default now()
);

create table if not exists public.ortho_photos (
  id uuid primary key default gen_random_uuid(),
  ortho_case_id uuid not null references public.ortho_cases (id) on delete cascade,
  path text not null,
  created_at timestamptz not null default now()
);

-- ---------- صلاحية أول حساب = الدكتور ----------
-- أي حساب بيتسجل: لو لسه مفيش دكتور في النظام بيبقى هو الدكتور،
-- وأي حساب بعد كده بيبقى مساعدة تلقائياً

create or replace function public.assign_profile_role()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from public.profiles where role = 'doctor') then
    new.role := 'assistant';
  else
    new.role := 'doctor';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_assign_profile_role on public.profiles;
create trigger trg_assign_profile_role
  before insert on public.profiles
  for each row execute function public.assign_profile_role();

-- ---------- الصلاحيات (RLS) ----------
-- أي مستخدم مسجل دخول يقدر يقرأ ويضيف ويعدل ويمسح
-- (إخفاء الإجماليات عن المساعدة بيتم من التطبيق نفسه)

grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;

alter table public.profiles enable row level security;
alter table public.patients enable row level security;
alter table public.cases enable row level security;
alter table public.case_photos enable row level security;
alter table public.expenses enable row level security;
alter table public.appointments enable row level security;
alter table public.ortho_cases enable row level security;
alter table public.ortho_payments enable row level security;
alter table public.ortho_visits enable row level security;
alter table public.ortho_photos enable row level security;

drop policy if exists "authenticated full access" on public.profiles;
drop policy if exists "authenticated full access" on public.patients;
drop policy if exists "authenticated full access" on public.cases;
drop policy if exists "authenticated full access" on public.case_photos;
drop policy if exists "authenticated full access" on public.expenses;
drop policy if exists "authenticated full access" on public.appointments;
drop policy if exists "authenticated full access" on public.ortho_cases;
drop policy if exists "authenticated full access" on public.ortho_payments;
drop policy if exists "authenticated full access" on public.ortho_visits;
drop policy if exists "authenticated full access" on public.ortho_photos;

create policy "authenticated full access" on public.profiles
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.patients
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.cases
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.case_photos
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.expenses
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.appointments
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.ortho_cases
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.ortho_payments
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.ortho_visits
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.ortho_photos
  for all to authenticated using (true) with check (true);

grant select, insert, update, delete on public.ortho_photos to authenticated;

-- ---------- مخزن صور الحالات والأشعات ----------

insert into storage.buckets (id, name, public)
values ('case-photos', 'case-photos', false)
on conflict (id) do nothing;

drop policy if exists "case photos select" on storage.objects;
drop policy if exists "case photos insert" on storage.objects;
drop policy if exists "case photos delete" on storage.objects;

create policy "case photos select" on storage.objects
  for select to authenticated
  using (bucket_id = 'case-photos');

create policy "case photos insert" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'case-photos');

create policy "case photos delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'case-photos');
