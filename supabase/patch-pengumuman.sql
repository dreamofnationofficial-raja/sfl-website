-- =====================================================================
-- PATCH: Pengumuman untuk Akun Tim
-- Admin menulis pengumuman (semua akun / peserta event tertentu / kategori tertentu).
-- Akun sekolah hanya bisa MEMBACA pengumuman yang ditujukan kepadanya.
-- Aman dijalankan ulang (idempotent). Tidak menghapus data.
-- =====================================================================

create table if not exists public.pengumuman (
  id          uuid primary key default gen_random_uuid(),
  season      int  not null default 2027,
  judul       text not null check (char_length(judul) between 3 and 120),
  isi         text not null check (char_length(isi) between 1 and 4000),
  agenda_id   uuid references public.agenda on delete set null,   -- null = semua akun tim
  kategori    text check (kategori is null or kategori in ('U-8','U-10','U-12')),
  penting     boolean not null default false,
  sematkan    boolean not null default false,
  tampil      boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists pengumuman_season_idx on public.pengumuman(season, created_at desc);

alter table public.pengumuman enable row level security;

-- Sekolah: hanya pengumuman yang tampil & ditujukan kepadanya.
--  agenda_id null + kategori null  → semua akun tim
--  agenda_id diisi                 → sekolah yang punya tim di event itu
--  kategori diisi                  → sekolah yang punya tim di kategori itu (di event itu bila diisi, atau di musim itu)
drop policy if exists pengumuman_read on public.pengumuman;
create policy pengumuman_read on public.pengumuman for select using (
  public.is_admin()
  or (
    tampil
    and exists (select 1 from public.schools s where s.id = auth.uid())
    and (
      (agenda_id is null and kategori is null)
      or exists (
        select 1 from public.teams t
        where t.school_id = auth.uid()
          and t.season = pengumuman.season
          and (pengumuman.agenda_id is null or t.agenda_id = pengumuman.agenda_id)
          and (pengumuman.kategori is null or t.kategori = pengumuman.kategori)
      )
    )
  )
);
drop policy if exists pengumuman_admin_ins on public.pengumuman;
create policy pengumuman_admin_ins on public.pengumuman for insert with check (public.is_admin());
drop policy if exists pengumuman_admin_upd on public.pengumuman;
create policy pengumuman_admin_upd on public.pengumuman for update using (public.is_admin()) with check (public.is_admin());
drop policy if exists pengumuman_admin_del on public.pengumuman;
create policy pengumuman_admin_del on public.pengumuman for delete using (public.is_admin());

create or replace function public.pengumuman_touch() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;
drop trigger if exists pengumuman_touch on public.pengumuman;
create trigger pengumuman_touch before update on public.pengumuman
  for each row execute function public.pengumuman_touch();

grant select, insert, update, delete on public.pengumuman to authenticated;
