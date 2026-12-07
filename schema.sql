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


-- ============================================================
-- إضافة: المخزن بالتصنيفات وخريطة الأسنان (إضافي — مش بيمسح حاجة)
-- ============================================================

-- ---------- 1) تصنيفات المخزن ----------
create table if not exists public.inventory_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now()
);

-- ---------- 2) أصناف المخزن ----------
create table if not exists public.inventory_items (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category_id uuid references public.inventory_categories (id) on delete set null,
  unit text not null default 'علبة',
  qty numeric not null default 0,
  min_qty numeric not null default 0,
  supplier text,
  unit_cost numeric not null default 0,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

-- لو الجدول كان اتعمل قبل كده من غير التصنيف
alter table public.inventory_items
  add column if not exists category_id uuid references public.inventory_categories (id) on delete set null;

create index if not exists inventory_items_category_idx on public.inventory_items (category_id);

-- ---------- 3) حركة المخزن (وارد / صرف) ----------
create table if not exists public.inventory_movements (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.inventory_items (id) on delete cascade,
  date date not null default current_date,
  direction text not null check (direction in ('in', 'out')),
  qty numeric not null check (qty > 0),
  unit_cost numeric not null default 0,
  case_id uuid references public.cases (id) on delete set null,
  note text,
  created_at timestamptz not null default now()
);

create index if not exists inventory_movements_item_idx on public.inventory_movements (item_id);
create index if not exists inventory_movements_case_idx on public.inventory_movements (case_id);
create index if not exists inventory_movements_date_idx on public.inventory_movements (date);

-- ---------- 4) رصيد الصنف يتحدّث تلقائياً مع كل حركة ----------
create or replace function public.apply_inventory_movement()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (tg_op = 'INSERT') then
    update public.inventory_items
       set qty = qty + case when new.direction = 'in' then new.qty else -new.qty end
     where id = new.item_id;
    return new;
  elsif (tg_op = 'UPDATE') then
    update public.inventory_items
       set qty = qty - case when old.direction = 'in' then old.qty else -old.qty end
     where id = old.item_id;
    update public.inventory_items
       set qty = qty + case when new.direction = 'in' then new.qty else -new.qty end
     where id = new.item_id;
    return new;
  elsif (tg_op = 'DELETE') then
    update public.inventory_items
       set qty = qty - case when old.direction = 'in' then old.qty else -old.qty end
     where id = old.item_id;
    return old;
  end if;
  return null;
end;
$$;

drop trigger if exists trg_apply_inventory_movement on public.inventory_movements;
create trigger trg_apply_inventory_movement
  after insert or update or delete on public.inventory_movements
  for each row execute function public.apply_inventory_movement();

-- ---------- 5) خريطة الأسنان لكل مريض ----------
create table if not exists public.tooth_records (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.patients (id) on delete cascade,
  tooth int not null,
  condition text,
  note text,
  updated_at timestamptz not null default now(),
  unique (patient_id, tooth)
);

create index if not exists tooth_records_patient_idx on public.tooth_records (patient_id);

-- ---------- 6) تصنيفات البداية ----------
-- بتتحط مرة واحدة بس، ولو الجدول فيه تصنيفات مش هيتكرر
insert into public.inventory_categories (name)
select v.name
from (values
  ('حشو عصب'),
  ('حشو عادي / أوبرتيف'),
  ('أطفال'),
  ('طرابيش'),
  ('رابربيز')
) as v(name)
where not exists (select 1 from public.inventory_categories);

-- ---------- 7) الصلاحيات (نفس أسلوب باقي الجداول) ----------
grant select, insert, update, delete on public.inventory_categories to authenticated;
grant select, insert, update, delete on public.inventory_items to authenticated;
grant select, insert, update, delete on public.inventory_movements to authenticated;
grant select, insert, update, delete on public.tooth_records to authenticated;

alter table public.inventory_categories enable row level security;
alter table public.inventory_items enable row level security;
alter table public.inventory_movements enable row level security;
alter table public.tooth_records enable row level security;

drop policy if exists "authenticated full access" on public.inventory_categories;
drop policy if exists "authenticated full access" on public.inventory_items;
drop policy if exists "authenticated full access" on public.inventory_movements;
drop policy if exists "authenticated full access" on public.tooth_records;

create policy "authenticated full access" on public.inventory_categories
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.inventory_items
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.inventory_movements
  for all to authenticated using (true) with check (true);
create policy "authenticated full access" on public.tooth_records
  for all to authenticated using (true) with check (true);

-- ============================================================
-- خلاص. التطبيق هيلاقي الجداول دي ويشتغل بيها على طول.
-- ============================================================
