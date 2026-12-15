-- =====================================================================
-- PATCH: "PEMAIN SAYA" (daftar pemain & official tersimpan di akun sekolah).
-- Jalankan SEKALI di Supabase -> SQL Editor -> New query -> Run.
-- Aman dijalankan ulang; tidak ada data yang dihapus atau diubah. Sudah termasuk di schema.sql.
-- =====================================================================
-- =====================================================================
-- "PEMAIN SAYA": daftar pemain & official tersimpan di akun sekolah (lintas musim)
-- Sekolah bisa menambah/merapikan kapan saja; saat mendaftar tim tinggal memilih.
-- Baris tim (players/officials) tetap salinan per musim yang diverifikasi panitia.
-- =====================================================================
create table if not exists public.anggota (
  id          uuid primary key default gen_random_uuid(),
  school_id   uuid not null references public.schools on delete cascade,
  jenis       text not null check (jenis in ('pemain','official')),
  nama        text not null check (char_length(nama) between 2 and 80),
  tgl_lahir   date,
  no_punggung int  check (no_punggung between 1 and 99),
  posisi      text,
  peran       text check (peran in ('pelatih','asisten_pelatih')),
  wa          text,
  foto_path   text,
  akta_path   text,
  raport_path text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  check (jenis = 'official' or tgl_lahir is not null),
  check (jenis = 'pemain' or peran is not null)
);
create index if not exists anggota_school_idx on public.anggota(school_id);
-- tanpa foreign key: menghapus data di "Pemain saya" tidak boleh mengubah baris tim yang sudah diverifikasi
alter table public.players   add column if not exists anggota_id uuid;
alter table public.officials add column if not exists anggota_id uuid;

create or replace function public.anggota_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now();
  if public.is_admin() or auth.role() = 'service_role' or auth.uid() is null then return new; end if;
  if split_part(coalesce(new.foto_path, auth.uid()::text), '/', 1) <> auth.uid()::text
     or split_part(coalesce(new.akta_path, auth.uid()::text), '/', 1) <> auth.uid()::text
     or split_part(coalesce(new.raport_path, auth.uid()::text), '/', 1) <> auth.uid()::text then
    raise exception 'File dokumen tidak valid.';
  end if;
  if tg_op = 'UPDATE' then new.id := old.id; new.created_at := old.created_at; end if;
  new.school_id := auth.uid();
  return new;
end $$;
drop trigger if exists anggota_guard on public.anggota;
create trigger anggota_guard before insert or update on public.anggota
  for each row execute function public.anggota_guard();

alter table public.anggota enable row level security;
drop policy if exists anggota_own on public.anggota;
create policy anggota_own on public.anggota for all
  using (school_id = auth.uid() or public.is_admin()) with check (school_id = auth.uid() or public.is_admin());
grant select, insert, update, delete on public.anggota to authenticated;
revoke all on public.anggota from anon;

-- Isi awal dari data pemain & official yang sudah pernah didaftarkan (sekali; tidak mengubah baris tim)
insert into public.anggota (school_id, jenis, nama, tgl_lahir, no_punggung, posisi, foto_path, akta_path, raport_path, created_at)
select distinct on (p.school_id, lower(trim(p.nama)), p.tgl_lahir)
       p.school_id, 'pemain', trim(p.nama), p.tgl_lahir, p.no_punggung, p.posisi, p.foto_path, p.akta_path, p.raport_path, p.created_at
  from public.players p
 where not exists (select 1 from public.anggota a where a.school_id = p.school_id and a.jenis = 'pemain'
                     and lower(trim(a.nama)) = lower(trim(p.nama)) and a.tgl_lahir = p.tgl_lahir)
 order by p.school_id, lower(trim(p.nama)), p.tgl_lahir, p.created_at desc;
insert into public.anggota (school_id, jenis, nama, peran, wa, foto_path, created_at)
select distinct on (o.school_id, lower(trim(o.nama)))
       o.school_id, 'official', trim(o.nama), o.peran, o.wa, o.foto_path, o.created_at
  from public.officials o
 where not exists (select 1 from public.anggota a where a.school_id = o.school_id and a.jenis = 'official'
                     and lower(trim(a.nama)) = lower(trim(o.nama)))
 order by o.school_id, lower(trim(o.nama)), o.created_at desc;

-- penjaga data tim: kenali tautan ke "Pemain saya"
create or replace function public.players_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text;
begin
  if public.is_admin() or auth.role() = 'service_role' then
    -- nomor ID card dibuat otomatis saat pemain pertama kali disetujui, contoh: SFL27-U10-0007
    if new.status = 'disetujui' and new.kode_id is null then
      select 'SFL' || right(t.season::text, 2) || '-' || replace(t.kategori, '-', '') into k
        from public.teams t where t.id = new.team_id;
      new.kode_id := k || '-' || lpad(nextval('public.player_kode_seq')::text, 4, '0');
    end if;
    if new.qr_token is null then new.qr_token := replace(gen_random_uuid()::text, '-', ''); end if;
    return new;
  end if;
  -- oleh sekolah: dokumen hanya boleh dari folder sekolah sendiri
  if split_part(coalesce(new.foto_path, auth.uid()::text), '/', 1) <> auth.uid()::text
     or split_part(coalesce(new.akta_path, auth.uid()::text), '/', 1) <> auth.uid()::text
     or split_part(coalesce(new.raport_path, auth.uid()::text), '/', 1) <> auth.uid()::text then
    raise exception 'File dokumen tidak valid.';
  end if;
  if tg_op = 'UPDATE' then
    new.id := old.id; new.team_id := old.team_id; new.kode_id := old.kode_id; new.created_at := old.created_at;
    new.qr_token := old.qr_token; new.asal_player_id := old.asal_player_id; new.anggota_id := old.anggota_id;
  else
    new.kode_id := null; new.qr_token := replace(gen_random_uuid()::text, '-', '');
    if new.asal_player_id is not null and not exists
       (select 1 from public.players x where x.id = new.asal_player_id and x.school_id = auth.uid()) then
      new.asal_player_id := null;
    end if;
    if new.anggota_id is not null and not exists
       (select 1 from public.anggota a where a.id = new.anggota_id and a.school_id = auth.uid()) then
      new.anggota_id := null;
    end if;
  end if;
  -- status kembali "menunggu" setiap kali data diubah
  new.school_id := auth.uid(); new.status := 'menunggu'; new.catatan_admin := null;
  return new;
end $$;

create or replace function public.officials_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text;
begin
  if public.is_admin() or auth.role() = 'service_role' then
    -- contoh nomor: SFL27-OF-0003
    if new.status = 'disetujui' and new.kode_id is null then
      select 'SFL' || right(t.season::text, 2) || '-OF' into k from public.teams t where t.id = new.team_id;
      new.kode_id := k || '-' || lpad(nextval('public.official_kode_seq')::text, 4, '0');
    end if;
    return new;
  end if;
  if split_part(coalesce(new.foto_path, auth.uid()::text), '/', 1) <> auth.uid()::text then
    raise exception 'File foto tidak valid.';
  end if;
  if tg_op = 'UPDATE' then
    new.id := old.id; new.team_id := old.team_id; new.kode_id := old.kode_id; new.created_at := old.created_at;
    new.qr_token := old.qr_token; new.asal_official_id := old.asal_official_id; new.anggota_id := old.anggota_id;
  else
    new.kode_id := null; new.qr_token := replace(gen_random_uuid()::text, '-', '');
    if new.asal_official_id is not null and not exists
       (select 1 from public.officials x where x.id = new.asal_official_id and x.school_id = auth.uid()) then
      new.asal_official_id := null;
    end if;
    if new.anggota_id is not null and not exists
       (select 1 from public.anggota a where a.id = new.anggota_id and a.school_id = auth.uid()) then
      new.anggota_id := null;
    end if;
  end if;
  new.school_id := auth.uid(); new.status := 'menunggu'; new.catatan_admin := null;
  return new;
end $$;
