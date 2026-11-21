-- =====================================================================
-- SFL PORTAL — skema database Supabase
-- Cara pakai: Supabase → SQL Editor → New query → tempel SEMUA isi file ini → Run.
-- Aman dijalankan ulang (idempotent) untuk update berikutnya.
-- =====================================================================

-- ---------- TABEL ----------
create table if not exists public.schools (
  id          uuid primary key references auth.users on delete cascade,
  nama        text not null,
  kota        text not null,
  alamat      text,
  pic_nama    text not null,
  pic_wa      text not null,
  email       text,
  created_at  timestamptz not null default now()
);

create table if not exists public.admins (
  user_id     uuid primary key references auth.users on delete cascade,
  nama        text,
  created_at  timestamptz not null default now()
);

create table if not exists public.teams (
  id                uuid primary key default gen_random_uuid(),
  school_id         uuid not null references public.schools on delete cascade,
  season            int  not null default 2027,
  kompetisi         text not null default 'Regional Series',
  kategori          text not null check (kategori in ('U-8','U-10','U-12')),
  kota              text not null,
  head_coach        text,
  head_coach_wa     text,
  surat_path        text,
  bukti_bayar_path  text,
  persetujuan_ortu  boolean not null default false,
  status            text not null default 'draft'
                    check (status in ('draft','diajukan','perlu_perbaikan','disetujui')),
  status_bayar      text not null default 'belum'
                    check (status_bayar in ('belum','menunggu_cek','lunas','ditolak')),
  catatan_admin     text,
  submitted_at      timestamptz,
  created_at        timestamptz not null default now(),
  unique (school_id, season, kategori)
);

create table if not exists public.players (
  id            uuid primary key default gen_random_uuid(),
  team_id       uuid not null references public.teams on delete cascade,
  school_id     uuid not null references public.schools on delete cascade,
  nama          text not null,
  tgl_lahir     date not null,
  no_punggung   int check (no_punggung between 1 and 99),
  posisi        text,
  foto_path     text,
  akta_path     text,
  raport_path   text,
  status        text not null default 'menunggu' check (status in ('menunggu','disetujui','ditolak')),
  catatan_admin text,
  kode_id       text unique,
  created_at    timestamptz not null default now()
);
create index if not exists players_team_idx on public.players(team_id);
create index if not exists teams_school_idx on public.teams(school_id);
-- Nomor punggung unik dalam satu tim (dipakai untuk mencatat pencetak gol)
create unique index if not exists players_team_nopunggung_uq on public.players(team_id, no_punggung) where no_punggung is not null;
create sequence if not exists public.player_kode_seq;

-- ---------- FUNGSI BANTU ----------
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

create or replace function public.team_editable(t uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.teams
                 where id = t and school_id = auth.uid() and status in ('draft','perlu_perbaikan'));
$$;

-- Akun sekolah otomatis dibuat saat daftar (data dari formulir pendaftaran)
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(new.raw_user_meta_data->>'role', '') = 'sekolah' then
    insert into public.schools (id, nama, kota, pic_nama, pic_wa, email)
    values (new.id,
            coalesce(nullif(trim(new.raw_user_meta_data->>'nama_sekolah'), ''), 'Sekolah tanpa nama'),
            coalesce(nullif(trim(new.raw_user_meta_data->>'kota'), ''), '-'),
            coalesce(nullif(trim(new.raw_user_meta_data->>'pic_nama'), ''), '-'),
            coalesce(nullif(trim(new.raw_user_meta_data->>'pic_wa'), ''), '-'),
            new.email)
    on conflict (id) do nothing;
  end if;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- PENJAGA DATA (sekolah tidak bisa mengubah kolom milik admin) ----------
create or replace function public.teams_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.is_admin() then return new; end if;
  if tg_op = 'INSERT' then
    new.status := 'draft'; new.status_bayar := 'belum'; new.catatan_admin := null;
    new.submitted_at := null; new.bukti_bayar_path := null;
    return new;
  end if;
  -- UPDATE oleh sekolah
  new.id := old.id; new.school_id := old.school_id; new.season := old.season;
  new.kompetisi := old.kompetisi; new.catatan_admin := old.catatan_admin; new.created_at := old.created_at;
  -- pembayaran: sekolah hanya bisa mengirim bukti (→ menunggu_cek) selama belum lunas
  if old.status_bayar = 'lunas' then
    new.status_bayar := old.status_bayar; new.bukti_bayar_path := old.bukti_bayar_path;
  elsif new.status_bayar is distinct from old.status_bayar
        and not (new.status_bayar = 'menunggu_cek' and new.bukti_bayar_path is not null) then
    new.status_bayar := old.status_bayar;
  end if;
  -- data tim terkunci selama diverifikasi / setelah disetujui
  if old.status in ('diajukan','disetujui') then
    new.kategori := old.kategori; new.kota := old.kota; new.head_coach := old.head_coach;
    new.head_coach_wa := old.head_coach_wa; new.surat_path := old.surat_path;
    new.persetujuan_ortu := old.persetujuan_ortu; new.status := old.status; new.submitted_at := old.submitted_at;
  else
    if new.status not in ('draft','diajukan') then new.status := old.status; end if;
    if new.status = 'diajukan' then
      if new.surat_path is null or not new.persetujuan_ortu then
        raise exception 'Lengkapi surat keterangan sekolah dan centang persetujuan orang tua sebelum mengajukan.';
      end if;
      if not exists (select 1 from public.players where team_id = new.id) then
        raise exception 'Tambahkan pemain sebelum mengajukan verifikasi.';
      end if;
      if exists (select 1 from public.players where team_id = new.id
                 and (foto_path is null or akta_path is null or raport_path is null or no_punggung is null)) then
        raise exception 'Masih ada pemain yang data/dokumennya belum lengkap (nomor punggung, foto, akta, rapor).';
      end if;
      new.submitted_at := now();
    end if;
  end if;
  return new;
end $$;
drop trigger if exists teams_guard on public.teams;
create trigger teams_guard before insert or update on public.teams
  for each row execute function public.teams_guard();

create or replace function public.players_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text;
begin
  if public.is_admin() then
    -- nomor ID card dibuat otomatis saat pemain pertama kali disetujui, contoh: SFL27-U10-0007
    if new.status = 'disetujui' and new.kode_id is null then
      select 'SFL' || right(t.season::text, 2) || '-' || replace(t.kategori, '-', '') into k
        from public.teams t where t.id = new.team_id;
      new.kode_id := k || '-' || lpad(nextval('public.player_kode_seq')::text, 4, '0');
    end if;
    return new;
  end if;
  -- oleh sekolah: status kembali "menunggu" setiap kali data diubah
  if tg_op = 'UPDATE' then
    new.id := old.id; new.team_id := old.team_id; new.kode_id := old.kode_id; new.created_at := old.created_at;
  else
    new.kode_id := null;
  end if;
  new.school_id := auth.uid(); new.status := 'menunggu'; new.catatan_admin := null;
  return new;
end $$;
drop trigger if exists players_guard on public.players;
create trigger players_guard before insert or update on public.players
  for each row execute function public.players_guard();

-- ---------- ROW LEVEL SECURITY ----------
alter table public.schools enable row level security;
alter table public.admins  enable row level security;
alter table public.teams   enable row level security;
alter table public.players enable row level security;

drop policy if exists schools_select on public.schools;
create policy schools_select on public.schools for select using (id = auth.uid() or public.is_admin());
drop policy if exists schools_update on public.schools;
create policy schools_update on public.schools for update using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

drop policy if exists admins_select on public.admins;
create policy admins_select on public.admins for select using (user_id = auth.uid() or public.is_admin());

drop policy if exists teams_select on public.teams;
create policy teams_select on public.teams for select using (school_id = auth.uid() or public.is_admin());
drop policy if exists teams_insert on public.teams;
create policy teams_insert on public.teams for insert with check (school_id = auth.uid() or public.is_admin());
drop policy if exists teams_update on public.teams;
create policy teams_update on public.teams for update using (school_id = auth.uid() or public.is_admin());
drop policy if exists teams_delete on public.teams;
create policy teams_delete on public.teams for delete
  using ((school_id = auth.uid() and status = 'draft' and status_bayar = 'belum') or public.is_admin());

drop policy if exists players_select on public.players;
create policy players_select on public.players for select using (school_id = auth.uid() or public.is_admin());
drop policy if exists players_insert on public.players;
create policy players_insert on public.players for insert
  with check (public.team_editable(team_id) or public.is_admin());
drop policy if exists players_update on public.players;
create policy players_update on public.players for update
  using ((school_id = auth.uid() and public.team_editable(team_id)) or public.is_admin());
drop policy if exists players_delete on public.players;
create policy players_delete on public.players for delete
  using ((school_id = auth.uid() and public.team_editable(team_id)) or public.is_admin());

-- Izin akses untuk pengguna yang sudah login (RLS di atas tetap membatasi baris mana yang boleh dilihat/diubah)
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.schools, public.teams, public.players to authenticated;
grant select on public.admins to authenticated;
grant usage, select on sequence public.player_kode_seq to authenticated;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.team_editable(uuid) to authenticated;
-- Pengunjung yang belum login tidak boleh menyentuh tabel apa pun
revoke all on public.schools, public.teams, public.players, public.admins from anon;

-- ---------- PENYIMPANAN DOKUMEN (privat, maks 5 MB, hanya JPG/PNG/WEBP/PDF) ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('dokumen', 'dokumen', false, 5242880, array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- File sekolah disimpan di folder <id akun sekolah>/... ; sekolah hanya bisa akses foldernya sendiri.
drop policy if exists dokumen_select on storage.objects;
create policy dokumen_select on storage.objects for select to authenticated
  using (bucket_id = 'dokumen' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
drop policy if exists dokumen_insert on storage.objects;
create policy dokumen_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'dokumen' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists dokumen_update on storage.objects;
create policy dokumen_update on storage.objects for update to authenticated
  using (bucket_id = 'dokumen' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists dokumen_delete on storage.objects;
create policy dokumen_delete on storage.objects for delete to authenticated
  using (bucket_id = 'dokumen' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));

-- =====================================================================
-- MENAMBAH ADMIN (jalankan terpisah, ganti email & nama):
--   1) Supabase → Authentication → Users → Add user → isi email + password admin
--   2) Jalankan:
--      insert into public.admins (user_id, nama)
--      select id, 'Nama Admin' from auth.users where email = 'admin@contoh.com'
--      on conflict do nothing;
-- =====================================================================
