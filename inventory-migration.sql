-- ============================================================
-- عيادة الغمري — إضافة المخزن (بتصنيفات) وخريطة الأسنان
-- الملف ده إضافي بس: مش بيمسح ومش بيغيّر أي بيانات موجودة.
-- الصقه كله في Supabase → SQL Editor → Run مرة واحدة.
-- ينفع تشغله أكتر من مرة، مش هيحصل مشكلة.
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
