-- تحديثات نسخة البرنامج v16 — شغّل الملف ده مرة واحدة بس في Supabase
-- (SQL Editor > New query > الصق > Run)

-- 1) علامة «ناقص» اليدوية في المخزن (الدكتور هو اللي يعلّم الصنف بنفسه)
alter table public.inventory_items
  add column if not exists is_low boolean not null default false;

-- 2) خانات العنوان والأدوية في ملف المريض
alter table public.patients
  add column if not exists address text;

alter table public.patients
  add column if not exists medications text;
