-- ============================================================
-- إضافة صور حالات التقويم (جدول ortho_photos)
-- الصق الملف ده كله في SQL Editor في Supabase واضغط Run (مرة واحدة بس)
-- الصور نفسها بتتخزن في نفس مخزن "case-photos" الموجود already
-- ============================================================

create table if not exists public.ortho_photos (
  id uuid primary key default gen_random_uuid(),
  ortho_case_id uuid not null references public.ortho_cases (id) on delete cascade,
  path text not null,
  created_at timestamptz not null default now()
);

alter table public.ortho_photos enable row level security;

grant select, insert, update, delete on public.ortho_photos to authenticated;

drop policy if exists "authenticated full access" on public.ortho_photos;

create policy "authenticated full access" on public.ortho_photos
  for all to authenticated using (true) with check (true);
