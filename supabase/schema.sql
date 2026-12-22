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

alter table public.schools add column if not exists logo_path text;   -- logo sekolah (bucket publik "logo")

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
  created_at        timestamptz not null default now()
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
-- =========================================================
-- KALENDER EVENT (agenda): event yang bisa diikuti sekolah dari akun tim.
-- Satu sekolah boleh ikut beberapa event semusim; satu tim per kategori per event.
-- =========================================================
create table if not exists public.agenda (
  id            uuid primary key default gen_random_uuid(),
  season        int  not null default 2027,
  kompetisi     text not null,
  kota          text,
  nama          text not null check (char_length(nama) between 3 and 80),
  tgl_mulai     date,
  tgl_selesai   date,
  venue         text,
  kategori      text[] not null default array['U-8','U-10','U-12'],
  kuota         int check (kuota is null or kuota between 1 and 200),
  status        text not null default 'segera' check (status in ('segera','buka','tutup','undangan','selesai')),
  batas_daftar  date,
  biaya         text,
  keterangan    text,
  created_at    timestamptz not null default now()
);
alter table public.teams add column if not exists agenda_id uuid references public.agenda on delete restrict;
create index if not exists teams_agenda_idx on public.teams(agenda_id);
alter table public.teams drop constraint if exists teams_school_id_season_kategori_key;
create unique index if not exists teams_agenda_kat_uq on public.teams
  (school_id, coalesce(agenda_id, '00000000-0000-0000-0000-000000000000'::uuid), season, kategori);

alter table public.agenda enable row level security;
drop policy if exists agenda_read on public.agenda;
create policy agenda_read on public.agenda for select using (true);
drop policy if exists agenda_admin on public.agenda;
create policy agenda_admin on public.agenda for all using (public.is_admin()) with check (public.is_admin());
grant select on public.agenda to anon, authenticated;
grant insert, update, delete on public.agenda to authenticated;

-- jumlah tim yang mengisi kuota (draft tidak dihitung)
create or replace function public.agenda_terisi(p_agenda uuid, p_kategori text) returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from public.teams
  where agenda_id = p_agenda and kategori = p_kategori and status in ('diajukan','perlu_perbaikan','disetujui');
$$;
create or replace function public.agenda_penuh(p_agenda uuid, p_kategori text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select a.kuota is not null and public.agenda_terisi(a.id, p_kategori) >= a.kuota
                   from public.agenda a where a.id = p_agenda), false);
$$;
revoke all on function public.agenda_terisi(uuid, text) from public, anon, authenticated;
revoke all on function public.agenda_penuh(uuid, text) from public, anon, authenticated;
-- publik: angka terisi per event & kategori (tanpa nama sekolah)
create or replace function public.agenda_kuota(p_season int) returns table(agenda_id uuid, kategori text, terisi int)
language sql stable security definer set search_path = public as $$
  select a.id, k, public.agenda_terisi(a.id, k) from public.agenda a, unnest(a.kategori) k where a.season = p_season;
$$;
grant execute on function public.agenda_kuota(int) to anon, authenticated;

-- isi awal kalender 2027 (sekali saja, bila belum ada event musim 2027); semua "segera", admin yang membuka
insert into public.agenda (season, kompetisi, kota, nama, tgl_mulai, kategori, kuota, status, keterangan)
select * from (values
  (2027, 'Regional Series', 'Jakarta',   'Regional Series Jakarta',   date '2027-01-31', array['U-8','U-10','U-12'], 10, 'segera', null),
  (2027, 'Regional Series', 'Bogor',     'Regional Series Bogor',     null::date,        array['U-8','U-10','U-12'], 10, 'segera', null),
  (2027, 'Regional Series', 'Depok',     'Regional Series Depok',     null::date,        array['U-8','U-10','U-12'], 10, 'segera', null),
  (2027, 'Regional Series', 'Tangerang', 'Regional Series Tangerang', null::date,        array['U-8','U-10','U-12'], 10, 'segera', null),
  (2027, 'Gladiator Community Shield', null, 'Gladiator Community Shield', null::date,   array['U-8','U-10','U-12'], 5, 'segera', null),
  (2027, 'Parent Cup', null, 'Parent Cup', null::date, array[]::text[], null, 'segera', 'Turnamen orang tua & wali murid sekolah peserta.'),
  (2027, 'Grand Champions', null, 'Grand Champions', null::date, array['U-8','U-10','U-12'], 8, 'undangan', 'Khusus juara & runner-up Regional Series.')
) v(season, kompetisi, kota, nama, tgl_mulai, kategori, kuota, status, keterangan)
where not exists (select 1 from public.agenda where season = 2027);

-- tim lama (sebelum kalender) ditautkan ke event Regional kotanya
update public.teams t set agenda_id = a.id
from public.agenda a
where t.agenda_id is null and a.season = t.season and a.kompetisi = t.kompetisi and a.kota = t.kota;

create or replace function public.teams_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare ag public.agenda%rowtype;
begin
  -- admin, kunci induk (service_role), atau SQL Editor/migrasi (tanpa login) → tidak dibatasi
  if public.is_admin() or auth.role() = 'service_role' or auth.uid() is null then return new; end if;
  if tg_op = 'INSERT' then
    -- sekolah mendaftar lewat kalender event
    if new.agenda_id is null then raise exception 'Pilih event dari kalender untuk mendaftarkan tim.'; end if;
    select * into ag from public.agenda where id = new.agenda_id;
    if not found or ag.status <> 'buka' then raise exception 'Pendaftaran event ini belum dibuka atau sudah ditutup.'; end if;
    if ag.batas_daftar is not null and ag.batas_daftar < (now() at time zone 'Asia/Jakarta')::date then
      raise exception 'Batas pendaftaran event ini sudah lewat.'; end if;
    if not (new.kategori = any(ag.kategori)) then raise exception 'Kategori % tidak dibuka di event ini.', new.kategori; end if;
    if public.agenda_penuh(ag.id, new.kategori) then raise exception 'Kuota % di event ini sudah penuh.', new.kategori; end if;
    new.season := ag.season; new.kompetisi := ag.kompetisi;
    new.kota := coalesce(ag.kota, (select kota from public.schools where id = new.school_id), '-');
    new.status := 'draft'; new.status_bayar := 'belum'; new.catatan_admin := null;
    new.submitted_at := null; new.bukti_bayar_path := null;
    return new;
  end if;
  -- UPDATE oleh sekolah
  new.id := old.id; new.school_id := old.school_id; new.season := old.season; new.agenda_id := old.agenda_id;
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
    new.kategori := old.kategori; new.kota := old.kota;
    if new.status not in ('draft','diajukan') then new.status := old.status; end if;
    if new.status = 'diajukan' then
      if new.surat_path is null or not new.persetujuan_ortu then
        raise exception 'Lengkapi surat keterangan sekolah dan centang persetujuan orang tua sebelum mengajukan.';
      end if;
      if not exists (select 1 from public.players where team_id = new.id) then
        raise exception 'Tambahkan pemain sebelum mengajukan verifikasi.';
      end if;
      if (select logo_path from public.schools where id = new.school_id) is null then
        raise exception 'Upload logo sekolah dulu (bagian Profil sekolah di halaman utama portal).';
      end if;
      if exists (select 1 from public.players where team_id = new.id
                 and (foto_path is null or akta_path is null or raport_path is null or no_punggung is null)) then
        raise exception 'Masih ada pemain yang data/dokumennya belum lengkap (nomor punggung, foto, akta, rapor).';
      end if;
      if old.status = 'draft' and old.agenda_id is not null and public.agenda_penuh(old.agenda_id, old.kategori) then
        raise exception 'Maaf, kuota % di event ini sudah penuh. Hubungi panitia untuk daftar tunggu.', old.kategori;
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

-- ---------- WAITING LIST (formulir di halaman utama sfliga.com) ----------
-- Pengunjung tanpa akun boleh MENGIRIM data, tapi tidak bisa membaca daftar. Hanya admin yang melihat.
create table if not exists public.waiting_list (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  season      int  not null default 2027,
  nama_sekolah text not null check (char_length(nama_sekolah) between 3 and 120),
  kategori    text[] not null default '{}' check (kategori <@ array['U-8','U-10','U-12']::text[] and cardinality(kategori) between 1 and 3),
  kota        text not null check (char_length(kota) <= 40),
  manajer     text not null check (char_length(manajer) between 2 and 80),
  wa          text not null check (wa ~ '^[0-9+ -]{9,16}$'),
  parent_cup  boolean not null default false,
  status      text not null default 'baru' check (status in ('baru','dihubungi','sudah_daftar','batal')),
  catatan     text check (char_length(catatan) <= 500)
);
alter table public.waiting_list enable row level security;
drop policy if exists wl_insert_public on public.waiting_list;
create policy wl_insert_public on public.waiting_list for insert to anon, authenticated
  with check (status = 'baru' and catatan is null);
drop policy if exists wl_admin on public.waiting_list;
create policy wl_admin on public.waiting_list for all to authenticated using (public.is_admin()) with check (public.is_admin());
revoke all on public.waiting_list from anon;
grant insert on public.waiting_list to anon;
grant select, insert, update, delete on public.waiting_list to authenticated;

-- ---------- LOGO SEKOLAH (publik: dipakai di website, bagan & konten Instagram) ----------
-- Bukan data pribadi. Hanya PNG/JPG/WEBP (tanpa SVG), maks 2 MB. Folder = id akun sekolah.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('logo', 'logo', true, 2097152, array['image/png','image/jpeg','image/webp'])
on conflict (id) do update set public = true, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;
drop policy if exists logo_insert on storage.objects;
create policy logo_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'logo' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
drop policy if exists logo_update on storage.objects;
create policy logo_update on storage.objects for update to authenticated
  using (bucket_id = 'logo' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
drop policy if exists logo_delete on storage.objects;
create policy logo_delete on storage.objects for delete to authenticated
  using (bucket_id = 'logo' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
drop policy if exists logo_select on storage.objects;
create policy logo_select on storage.objects for select to authenticated
  using (bucket_id = 'logo' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));

-- =====================================================================
-- MODUL PERTANDINGAN & BAGAN
-- Kompetisi (event) = satu kompetisi di satu kota untuk satu kategori, mis. Regional Series Jakarta U-10.
-- Skor laga = skor waktu normal (dihitung otomatis dari daftar gol).
-- Gladiator dicatat terpisah di laga dan TIDAK masuk daftar gol / top skor.
-- =====================================================================
create table if not exists public.events (
  id            uuid primary key default gen_random_uuid(),
  season        int  not null default 2027,
  kompetisi     text not null default 'Regional Series',
  kota          text,                                   -- kosong untuk Grand Champions / Super Cup
  kategori      text not null check (kategori in ('U-8','U-10','U-12')),
  venue         text,
  tgl_hari1     date,
  tgl_hari2     date,
  jumlah_grup   int  not null default 2 check (jumlah_grup between 0 and 8),
  ukuran_gugur  int  not null default 4 check (ukuran_gugur in (0,2,4,8,16)),
  pengaturan    jsonb not null default '{}'::jsonb,       -- jam mulai, durasi laga, jumlah lapangan
  publik        boolean not null default false,          -- tampil di sfliga.com
  status        text not null default 'persiapan' check (status in ('persiapan','berjalan','selesai')),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create unique index if not exists events_uq on public.events (season, kompetisi, coalesce(kota, ''), kategori);

create table if not exists public.event_teams (
  event_id          uuid not null references public.events on delete cascade,
  team_id           uuid not null references public.teams on delete cascade,
  grup              text,
  seed              int,
  peringkat_manual  int,           -- jalan terakhir bila panitia harus menetapkan urutan manual
  primary key (event_id, team_id)
);

create table if not exists public.matches (
  id             uuid primary key default gen_random_uuid(),
  event_id       uuid not null references public.events on delete cascade,
  kode           text not null,                          -- A1, B3, PF1, SF2, F, GL1 (Gladiator penentu grup)
  no_laga        int,
  fase           text not null check (fase in ('grup','gugur','penentu')),
  grup           text,
  ronde          int,                                    -- babak gugur: 1 = babak pertama
  posisi         int,
  hari           int  not null default 1 check (hari between 1 and 3),
  jam            time,
  lapangan       text,
  home_team_id   uuid references public.teams on delete set null,
  away_team_id   uuid references public.teams on delete set null,
  home_label     text,                                   -- label sebelum tim diketahui, mis. "Juara Grup A"
  away_label     text,
  skor_home      int  not null default 0,
  skor_away      int  not null default 0,
  status         text not null default 'terjadwal' check (status in ('terjadwal','berlangsung','selesai')),
  glad_pemenang  uuid references public.teams on delete set null,
  glad_fase      text check (glad_fase in ('3v3','2v2','1v1','penalti')),
  glad_detik     int  check (glad_detik between 0 and 180),
  glad_no        int  check (glad_no between 1 and 99),
  glad_player_id uuid references public.players on delete set null,
  pen_home       int  check (pen_home >= 0),
  pen_away       int  check (pen_away >= 0),
  next_match_id  uuid references public.matches on delete set null,
  next_slot      text check (next_slot in ('home','away')),
  catatan        text,
  updated_at     timestamptz not null default now(),
  unique (event_id, kode)
);
create index if not exists matches_event_idx on public.matches(event_id);

create table if not exists public.goals (
  id           uuid primary key default gen_random_uuid(),
  match_id     uuid not null references public.matches on delete cascade,
  team_id      uuid not null references public.teams on delete cascade,   -- tim yang MENDAPAT gol
  jenis        text not null default 'biasa' check (jenis in ('biasa','penalti','bunuh_diri')),
  no_punggung  int  check (no_punggung between 1 and 99),                 -- untuk bunuh diri: nomor pemain lawan
  player_id    uuid references public.players on delete set null,          -- diisi otomatis dari nomor punggung
  menit        int  check (menit between 0 and 120),
  created_by   uuid default auth.uid(),
  created_at   timestamptz not null default now()
);
create index if not exists goals_match_idx on public.goals(match_id);

-- Pemenang laga: skor waktu normal; jika imbang (atau laga penentu) → pemenang Gladiator
create or replace function public.match_winner(m public.matches) returns uuid
language sql immutable as $$
  select case
    when m.status <> 'selesai' or m.home_team_id is null or m.away_team_id is null then null
    when m.fase <> 'penentu' and m.skor_home > m.skor_away then m.home_team_id
    when m.fase <> 'penentu' and m.skor_away > m.skor_home then m.away_team_id
    else m.glad_pemenang end;
$$;

-- Nama pemain yang tampil publik: nama depan + inisial (data anak, UU PDP). Contoh: "Raka P.", "M. Fajar R."
create or replace function public.nama_publik(n text) returns text
language sql immutable as $$
  with w as (select regexp_split_to_array(initcap(trim(regexp_replace(coalesce(n, ''), '\s+', ' ', 'g'))), ' ') a)
  select case
    when n is null or trim(n) = '' then null
    when lower(a[1]) in ('muhammad','muhamad','mohammad','mohamad','mochammad','mochamad','muhammmad','moh','moh.','muh','muh.','m','m.','mhd','mhd.')
         and array_length(a, 1) >= 2
      then 'M. ' || a[2] || coalesce(' ' || left(a[3], 1) || '.', '')
    else a[1] || coalesce(' ' || left(a[2], 1) || '.', '') end
  from w;
$$;

create or replace function public.touch_updated() returns trigger
language plpgsql as $$ begin new.updated_at := now(); return new; end $$;
drop trigger if exists events_touch on public.events;
create trigger events_touch before update on public.events for each row execute function public.touch_updated();

-- Penjaga data laga
create or replace function public.matches_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare wt uuid;
begin
  new.updated_at := now();
  if new.home_team_id is not null and new.home_team_id = new.away_team_id then
    raise exception 'Tim kandang dan tamu tidak boleh sama.';
  end if;
  if tg_op = 'UPDATE' and (new.home_team_id is distinct from old.home_team_id or new.away_team_id is distinct from old.away_team_id)
     and exists (select 1 from public.goals where match_id = new.id) then
    raise exception 'Laga % sudah punya catatan gol. Hapus golnya dulu sebelum mengganti tim.', new.kode;
  end if;
  -- Gladiator
  if new.glad_pemenang is not null and new.glad_pemenang is distinct from new.home_team_id
     and new.glad_pemenang is distinct from new.away_team_id then
    new.glad_pemenang := null;
  end if;
  if new.glad_pemenang is null then
    new.glad_fase := null; new.glad_detik := null; new.glad_no := null; new.glad_player_id := null;
    new.pen_home := null; new.pen_away := null;
  elsif new.glad_fase = 'penalti' then
    new.glad_detik := null; new.glad_no := null; new.glad_player_id := null;
    if new.pen_home is null or new.pen_away is null or new.pen_home = new.pen_away then
      raise exception 'Isi skor adu penalti sudden death (tidak boleh imbang).';
    end if;
    wt := case when new.pen_home > new.pen_away then new.home_team_id else new.away_team_id end;
    if wt is distinct from new.glad_pemenang then
      raise exception 'Pemenang Gladiator tidak sesuai dengan skor adu penalti.';
    end if;
  else
    new.pen_home := null; new.pen_away := null;
    if new.glad_fase is null then raise exception 'Pilih fase Gladiator saat gol terjadi (3v3, 2v2, 1v1, atau penalti).'; end if;
    new.glad_player_id := (select id from public.players p
                           where p.team_id = new.glad_pemenang and p.no_punggung = new.glad_no and p.status = 'disetujui' limit 1);
  end if;
  if new.status = 'selesai' and new.fase in ('gugur','penentu') and public.match_winner(new) is null then
    if new.home_team_id is null or new.away_team_id is null then
      raise exception 'Laga % belum punya dua tim.', new.kode;
    end if;
    raise exception 'Laga % imbang: catat hasil Gladiator dulu sebelum menandai selesai.', new.kode;
  end if;
  return new;
end $$;
drop trigger if exists matches_guard on public.matches;
create trigger matches_guard before insert or update on public.matches
  for each row execute function public.matches_guard();

-- Pemenang babak gugur otomatis maju ke laga berikutnya
create or replace function public.matches_advance() returns trigger
language plpgsql security definer set search_path = public as $$
declare w uuid; nx public.matches;
begin
  if new.next_match_id is null or new.fase <> 'gugur' then return null; end if;
  w := public.match_winner(new);
  select * into nx from public.matches where id = new.next_match_id;
  if not found then return null; end if;
  if (new.next_slot = 'home' and nx.home_team_id is not distinct from w)
     or (new.next_slot = 'away' and nx.away_team_id is not distinct from w) then return null; end if;
  if nx.status <> 'terjadwal' then
    raise exception 'Laga % sudah dimulai/selesai. Kembalikan laga itu ke status Terjadwal dulu sebelum mengubah hasil laga %.', nx.kode, new.kode;
  end if;
  if new.next_slot = 'home' then update public.matches set home_team_id = w where id = nx.id;
  else update public.matches set away_team_id = w where id = nx.id; end if;
  return null;
end $$;
drop trigger if exists matches_advance on public.matches;
create trigger matches_advance after insert or update on public.matches
  for each row execute function public.matches_advance();

-- Penjaga gol: tim harus bermain di laga itu; pemain dicari otomatis dari nomor punggung (roster disetujui)
create or replace function public.goals_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare m public.matches; pt uuid;
begin
  if tg_op = 'UPDATE' then new.match_id := old.match_id; new.created_by := old.created_by; new.created_at := old.created_at; end if;
  select * into m from public.matches where id = new.match_id;
  if new.team_id is distinct from m.home_team_id and new.team_id is distinct from m.away_team_id then
    raise exception 'Tim ini tidak bermain di laga %.', m.kode;
  end if;
  pt := case when new.jenis = 'bunuh_diri'
             then case when new.team_id = m.home_team_id then m.away_team_id else m.home_team_id end
             else new.team_id end;
  new.player_id := (select id from public.players p
                    where p.team_id = pt and p.no_punggung = new.no_punggung and p.status = 'disetujui' limit 1);
  return new;
end $$;
drop trigger if exists goals_guard on public.goals;
create trigger goals_guard before insert or update on public.goals
  for each row execute function public.goals_guard();

-- Skor laga = jumlah gol yang tercatat
create or replace function public.goals_score() returns trigger
language plpgsql security definer set search_path = public as $$
declare mid uuid := coalesce(new.match_id, old.match_id);
begin
  update public.matches m set
    skor_home = (select count(*) from public.goals g where g.match_id = m.id and g.team_id = m.home_team_id),
    skor_away = (select count(*) from public.goals g where g.match_id = m.id and g.team_id = m.away_team_id)
  where m.id = mid;
  return null;
end $$;
drop trigger if exists goals_score on public.goals;
create trigger goals_score after insert or update or delete on public.goals
  for each row execute function public.goals_score();

alter table public.events      enable row level security;
alter table public.event_teams enable row level security;
alter table public.matches     enable row level security;
alter table public.goals       enable row level security;
drop policy if exists events_admin on public.events;
create policy events_admin on public.events for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists event_teams_admin on public.event_teams;
create policy event_teams_admin on public.event_teams for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists matches_admin on public.matches;
create policy matches_admin on public.matches for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists goals_admin on public.goals;
create policy goals_admin on public.goals for all using (public.is_admin()) with check (public.is_admin());
grant select, insert, update, delete on public.events, public.event_teams, public.matches, public.goals to authenticated;
revoke all on public.events, public.event_teams, public.matches, public.goals from anon;

-- Data publik untuk sfliga.com: hanya kompetisi yang dicentang "tampil di website".
-- Tidak memuat data pribadi selain nama sekolah dan nama pendek pencetak gol.
create or replace function public.sfl_public(p_season int default 2027) returns jsonb
language sql stable security definer set search_path = public as $$
  with ev as (select * from public.events where publik and season = p_season)
  select jsonb_build_object(
    'events', coalesce((select jsonb_agg(jsonb_build_object(
        'id', e.id, 'kompetisi', e.kompetisi, 'kota', e.kota, 'kategori', e.kategori, 'venue', e.venue,
        'tgl_hari1', e.tgl_hari1, 'tgl_hari2', e.tgl_hari2, 'jumlah_grup', e.jumlah_grup,
        'ukuran_gugur', e.ukuran_gugur, 'status', e.status,
        'diperbarui', greatest(e.updated_at, (select max(m.updated_at) from public.matches m where m.event_id = e.id)))) from ev e), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(jsonb_build_object(
        'event_id', et.event_id, 'team_id', et.team_id, 'nama', s.nama, 'logo', s.logo_path, 'grup', et.grup,
        'seed', et.seed, 'peringkat_manual', et.peringkat_manual))
      from public.event_teams et join ev on ev.id = et.event_id
      join public.teams t on t.id = et.team_id join public.schools s on s.id = t.school_id), '[]'::jsonb),
    'matches', coalesce((select jsonb_agg(jsonb_build_object(
        'id', m.id, 'event_id', m.event_id, 'kode', m.kode, 'no_laga', m.no_laga, 'fase', m.fase, 'grup', m.grup,
        'ronde', m.ronde, 'posisi', m.posisi, 'hari', m.hari, 'jam', m.jam, 'lapangan', m.lapangan,
        'home_team_id', m.home_team_id, 'away_team_id', m.away_team_id, 'home_label', m.home_label, 'away_label', m.away_label,
        'skor_home', m.skor_home, 'skor_away', m.skor_away, 'status', m.status,
        'glad_pemenang', m.glad_pemenang, 'glad_fase', m.glad_fase, 'glad_detik', m.glad_detik, 'glad_no', m.glad_no,
        'glad_nama', public.nama_publik(p.nama), 'pen_home', m.pen_home, 'pen_away', m.pen_away,
        'next_match_id', m.next_match_id, 'next_slot', m.next_slot))
      from public.matches m join ev on ev.id = m.event_id
      left join public.players p on p.id = m.glad_player_id), '[]'::jsonb),
    'goals', coalesce((select jsonb_agg(jsonb_build_object(
        'match_id', g.match_id, 'team_id', g.team_id, 'jenis', g.jenis, 'no', g.no_punggung, 'menit', g.menit,
        'player_id', g.player_id, 'nama', public.nama_publik(p.nama)) order by g.menit nulls last, g.created_at)
      from public.goals g join public.matches m on m.id = g.match_id join ev on ev.id = m.event_id
      left join public.players p on p.id = g.player_id), '[]'::jsonb),
    'waktu', now());
$$;
revoke all on function public.sfl_public(int) from public;
grant execute on function public.sfl_public(int) to anon, authenticated;

-- =====================================================================
-- MENAMBAH ADMIN (jalankan terpisah, ganti email & nama):
--   1) Supabase → Authentication → Users → Add user → isi email + password admin
--   2) Jalankan:
--      insert into public.admins (user_id, nama)
--      select id, 'Nama Admin' from auth.users where email = 'admin@contoh.com'
--      on conflict do nothing;
-- =====================================================================

-- =====================================================================
-- QR ID CARD, OFFICIAL TIM, REGISTRASI (CHECK-IN) & DATA PEMAIN TERSIMPAN
-- =====================================================================
-- kolom baru langsung terisi token acak untuk setiap pemain yang sudah ada
alter table public.players add column if not exists qr_token text not null default replace(gen_random_uuid()::text, '-', '');
create unique index if not exists players_qr_uq on public.players(qr_token);
alter table public.players add column if not exists asal_player_id uuid references public.players on delete set null;

-- ---------- OFFICIAL TIM (pelatih, asisten pelatih) — opsional ----------
create table if not exists public.officials (
  id              uuid primary key default gen_random_uuid(),
  team_id         uuid not null references public.teams on delete cascade,
  school_id       uuid not null references public.schools on delete cascade,
  peran           text not null check (peran in ('pelatih','asisten_pelatih')),
  nama            text not null check (char_length(nama) between 2 and 80),
  wa              text,
  foto_path       text,
  status          text not null default 'menunggu' check (status in ('menunggu','disetujui','ditolak')),
  catatan_admin   text,
  kode_id         text unique,
  qr_token        text not null unique default replace(gen_random_uuid()::text, '-', ''),
  asal_official_id uuid references public.officials on delete set null,
  created_at      timestamptz not null default now()
);
create index if not exists officials_team_idx on public.officials(team_id);
create sequence if not exists public.official_kode_seq;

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
drop trigger if exists officials_guard on public.officials;
create trigger officials_guard before insert or update on public.officials
  for each row execute function public.officials_guard();

alter table public.officials enable row level security;
drop policy if exists officials_select on public.officials;
create policy officials_select on public.officials for select using (school_id = auth.uid() or public.is_admin());
drop policy if exists officials_insert on public.officials;
create policy officials_insert on public.officials for insert
  with check (public.team_editable(team_id) or public.is_admin());
drop policy if exists officials_update on public.officials;
create policy officials_update on public.officials for update
  using ((school_id = auth.uid() and public.team_editable(team_id)) or public.is_admin());
drop policy if exists officials_delete on public.officials;
create policy officials_delete on public.officials for delete
  using ((school_id = auth.uid() and public.team_editable(team_id)) or public.is_admin());
grant select, insert, update, delete on public.officials to authenticated;
grant usage, select on sequence public.official_kode_seq to authenticated;
revoke all on public.officials from anon;

-- ---------- REGISTRASI: catatan kehadiran (satu kali per orang per hari) ----------
create table if not exists public.checkins (
  id          uuid primary key default gen_random_uuid(),
  tanggal     date not null default (now() at time zone 'Asia/Jakarta')::date,
  player_id   uuid references public.players on delete cascade,
  official_id uuid references public.officials on delete cascade,
  team_id     uuid references public.teams on delete cascade,
  checked_by  uuid default auth.uid(),
  created_at  timestamptz not null default now(),
  check (num_nonnulls(player_id, official_id) = 1)
);
create unique index if not exists checkins_player_uq on public.checkins(player_id, tanggal) where player_id is not null;
create unique index if not exists checkins_official_uq on public.checkins(official_id, tanggal) where official_id is not null;
create index if not exists checkins_tanggal_idx on public.checkins(tanggal);
alter table public.checkins enable row level security;
drop policy if exists checkins_admin on public.checkins;
create policy checkins_admin on public.checkins for all using (public.is_admin()) with check (public.is_admin());
grant select, insert, update, delete on public.checkins to authenticated;
revoke all on public.checkins from anon;

-- Scan QR / ketik nomor ID → data orang + boleh masuk atau tidak, lalu catat kehadiran.
-- Hanya panitia (admin). Isi QR bisa berupa URL utuh, token, atau nomor ID (SFL27-U10-0007).
-- ---------- SKUAD PER KOMPETISI (opsional, mis. Grand Champions) ----------
-- Bila sebuah tim punya skuad di satu kompetisi, hanya orang di skuad itu yang VALID saat registrasi.
-- Tim tanpa skuad: semua pemain & official yang disetujui tetap VALID.
create table if not exists public.event_squad (
  id          uuid primary key default gen_random_uuid(),
  event_id    uuid not null references public.events on delete cascade,
  team_id     uuid not null references public.teams on delete cascade,
  player_id   uuid references public.players on delete cascade,
  official_id uuid references public.officials on delete cascade,
  created_at  timestamptz not null default now(),
  check (num_nonnulls(player_id, official_id) = 1)
);
create unique index if not exists event_squad_player_uq on public.event_squad(event_id, player_id) where player_id is not null;
create unique index if not exists event_squad_official_uq on public.event_squad(event_id, official_id) where official_id is not null;
create index if not exists event_squad_team_idx on public.event_squad(event_id, team_id);
alter table public.event_squad enable row level security;
drop policy if exists event_squad_admin on public.event_squad;
create policy event_squad_admin on public.event_squad for all using (public.is_admin()) with check (public.is_admin());
grant select, insert, update, delete on public.event_squad to authenticated;
revoke all on public.event_squad from anon;

drop function if exists public.sfl_scan(text, boolean);
-- =====================================================================
-- PANEL LO (petugas lapangan & petugas registrasi) — akses link + PIN
-- LO tidak punya akun: admin membuat link + PIN per orang per tanggal.
-- Semua aksi LO lewat fungsi di bawah (bukan akses tabel langsung), jadi
-- LO hanya bisa: melihat & mengisi laga di lapangannya, atau scan ID card.
-- =====================================================================
create table if not exists public.lo_akses (
  id          uuid primary key default gen_random_uuid(),
  nama        text not null check (char_length(nama) between 2 and 60),
  peran       text not null check (peran in ('lapangan','registrasi')),
  tanggal     date not null,
  lapangan    text,
  token       text not null unique default replace(gen_random_uuid()::text, '-', ''),
  pin         text not null default lpad(floor(random() * 1000000)::int::text, 6, '0') check (pin ~ '^[0-9]{4,8}$'),
  aktif       boolean not null default true,
  gagal       int not null default 0,
  terakhir    timestamptz,
  created_at  timestamptz not null default now(),
  check (peran = 'registrasi' or coalesce(trim(lapangan), '') <> '')
);
create index if not exists lo_akses_tgl_idx on public.lo_akses(tanggal);
alter table public.lo_akses enable row level security;
drop policy if exists lo_akses_admin on public.lo_akses;
create policy lo_akses_admin on public.lo_akses for all using (public.is_admin()) with check (public.is_admin());
grant select, insert, update, delete on public.lo_akses to authenticated;
revoke all on public.lo_akses from anon;

-- Kartu kuning / merah per laga
create table if not exists public.kartu (
  id           uuid primary key default gen_random_uuid(),
  match_id     uuid not null references public.matches on delete cascade,
  team_id      uuid not null references public.teams on delete cascade,
  jenis        text not null check (jenis in ('kuning','merah')),
  no_punggung  int  check (no_punggung between 1 and 99),
  player_id    uuid references public.players on delete set null,
  menit        int  check (menit between 0 and 120),
  lo_id        uuid references public.lo_akses on delete set null,
  created_by   uuid default auth.uid(),
  created_at   timestamptz not null default now()
);
create index if not exists kartu_match_idx on public.kartu(match_id);
create or replace function public.kartu_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare m public.matches;
begin
  if tg_op = 'UPDATE' then new.match_id := old.match_id; new.created_at := old.created_at; end if;
  select * into m from public.matches where id = new.match_id;
  if new.team_id is distinct from m.home_team_id and new.team_id is distinct from m.away_team_id then
    raise exception 'Tim ini tidak bermain di laga %.', m.kode;
  end if;
  new.player_id := (select id from public.players p
                    where p.team_id = new.team_id and p.no_punggung = new.no_punggung and p.status = 'disetujui' limit 1);
  return new;
end $$;
drop trigger if exists kartu_guard on public.kartu;
create trigger kartu_guard before insert or update on public.kartu
  for each row execute function public.kartu_guard();
-- kartu ikut menandai laga "diperbarui" (website & admin melihat perubahan)
create or replace function public.kartu_touch() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.matches set updated_at = now() where id = coalesce(new.match_id, old.match_id);
  return null;
end $$;
drop trigger if exists kartu_touch on public.kartu;
create trigger kartu_touch after insert or update or delete on public.kartu
  for each row execute function public.kartu_touch();
alter table public.kartu enable row level security;
drop policy if exists kartu_admin on public.kartu;
create policy kartu_admin on public.kartu for all using (public.is_admin()) with check (public.is_admin());
grant select, insert, update, delete on public.kartu to authenticated;
revoke all on public.kartu from anon;

alter table public.goals    add column if not exists lo_id uuid references public.lo_akses on delete set null;
alter table public.checkins add column if not exists lo_id uuid references public.lo_akses on delete set null;

-- Foto untuk layar scan LO registrasi: tautan bertanda tangan (berbatas waktu) yang disiapkan admin.
-- LO tidak punya akses ke penyimpanan dokumen; ia hanya menerima foto orang yang ia scan.
create table if not exists public.lo_foto (
  path  text primary key,
  url   text not null,
  exp   timestamptz not null
);
alter table public.lo_foto enable row level security;
drop policy if exists lo_foto_admin on public.lo_foto;
create policy lo_foto_admin on public.lo_foto for all using (public.is_admin()) with check (public.is_admin());
grant select, insert, update, delete on public.lo_foto to authenticated;
revoke all on public.lo_foto from anon;

-- ---------- Scan inti (dipakai panel admin & panel LO registrasi) ----------
create or replace function public.sfl_scan_inti(p_kode text, p_catat boolean, p_season int, p_lo uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  k text := regexp_replace(trim(coalesce(p_kode, '')), '^.*[#/=]', '');
  pl public.players; ofc public.officials; t public.teams; s public.schools;
  jenis text; st text; alasan text[] := '{}'; jadwal text[]; prev timestamptz; baru timestamptz; nmain int;
  hari date := (now() at time zone 'Asia/Jakarta')::date;
begin
  if k = '' then return jsonb_build_object('found', false); end if;
  select * into pl from public.players where qr_token = k or upper(kode_id) = upper(k) limit 1;
  if found then jenis := 'pemain'; st := pl.status;
  else
    select * into ofc from public.officials where qr_token = k or upper(kode_id) = upper(k) limit 1;
    if not found then return jsonb_build_object('found', false); end if;
    jenis := 'official'; st := ofc.status;
  end if;
  select * into t from public.teams where id = coalesce(pl.team_id, ofc.team_id);
  select * into s from public.schools where id = t.school_id;
  if st = 'ditolak' then alasan := array_append(alasan, 'Data ditolak panitia');
  elsif st <> 'disetujui' then alasan := array_append(alasan, 'Belum diverifikasi panitia'); end if;
  if t.status <> 'disetujui' then alasan := array_append(alasan, 'Tim belum disetujui'); end if;
  if t.status_bayar <> 'lunas' then alasan := array_append(alasan, 'Pembayaran tim belum lunas'); end if;
  if p_season is not null and t.season <> p_season then alasan := array_append(alasan, ('Kartu musim ' || t.season || ', bukan musim ini')); end if;
  -- event hari ini yang diikuti tim ini; bila tim punya skuad di event itu, orangnya harus ada di skuad
  select count(*) into nmain
    from public.event_teams et join public.events e on e.id = et.event_id
   where et.team_id = t.id and hari in (e.tgl_hari1, e.tgl_hari2);
  select array_agg(e.kompetisi || coalesce(' ' || e.kota, '') || ' · ' || e.kategori order by e.kategori) into jadwal
    from public.event_teams et join public.events e on e.id = et.event_id
   where et.team_id = t.id and hari in (e.tgl_hari1, e.tgl_hari2)
     and (not exists (select 1 from public.event_squad q where q.event_id = e.id and q.team_id = t.id)
          or exists (select 1 from public.event_squad q where q.event_id = e.id
                     and (q.player_id = pl.id or q.official_id = ofc.id)));
  if nmain = 0 then alasan := array_append(alasan, 'Timnya tidak bertanding di event hari ini');
  elsif jadwal is null then alasan := array_append(alasan, 'Tidak terdaftar di skuad tim untuk event hari ini'); end if;
  select min(created_at) into prev from public.checkins
   where tanggal = hari and (player_id = pl.id or official_id = ofc.id);
  if p_catat and prev is null and cardinality(alasan) = 0 then
    insert into public.checkins (tanggal, player_id, official_id, team_id, lo_id)
    values (hari, pl.id, ofc.id, t.id, p_lo) returning created_at into baru;
  end if;
  return jsonb_build_object(
    'found', true, 'valid', cardinality(alasan) = 0, 'alasan', to_jsonb(alasan),
    'jenis', jenis, 'peran', ofc.peran, 'id', coalesce(pl.id, ofc.id),
    'nama', coalesce(pl.nama, ofc.nama), 'no_punggung', pl.no_punggung, 'tgl_lahir', pl.tgl_lahir,
    'kode_id', coalesce(pl.kode_id, ofc.kode_id), 'foto_path', coalesce(pl.foto_path, ofc.foto_path),
    'team_id', t.id, 'kategori', t.kategori, 'kota', t.kota, 'kompetisi', t.kompetisi, 'season', t.season,
    'sekolah', s.nama, 'logo_path', s.logo_path, 'jadwal', coalesce(to_jsonb(jadwal), '[]'::jsonb),
    'sudah_masuk', prev, 'masuk', baru);
end $$;
revoke all on function public.sfl_scan_inti(text, boolean, int, uuid) from public, anon, authenticated;

create or replace function public.sfl_scan(p_kode text, p_catat boolean default true, p_season int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not (public.is_admin() or auth.role() = 'service_role') then raise exception 'Khusus panitia SFL.'; end if;
  return public.sfl_scan_inti(p_kode, p_catat, p_season, null);
end $$;
revoke all on function public.sfl_scan(text, boolean, int) from public, anon;
grant execute on function public.sfl_scan(text, boolean, int) to authenticated;

-- ---------- Cek link + PIN LO ----------
-- Tidak memakai raise supaya hitungan PIN salah tetap tersimpan (10x salah → terkunci).
create or replace function public.lo_cek(p_token text, p_pin text) returns public.lo_akses
language plpgsql security definer set search_path = public as $$
declare a public.lo_akses;
begin
  select * into a from public.lo_akses where token = coalesce(p_token, '');
  if not found or not a.aktif or a.gagal >= 10 then return null; end if;
  if a.pin <> coalesce(trim(p_pin), '') then
    update public.lo_akses set gagal = gagal + 1 where id = a.id;
    return null;
  end if;
  update public.lo_akses set terakhir = now(), gagal = 0 where id = a.id;
  return a;
end $$;
revoke all on function public.lo_cek(text, text) from public, anon, authenticated;

create or replace function public.lo_tolak(p_token text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('error', case
    when a.id is null then 'Link LO tidak dikenal. Minta link terbaru ke panitia.'
    when not a.aktif then 'Akses LO ini sudah dinonaktifkan panitia.'
    when a.gagal >= 10 then 'Terlalu banyak PIN salah. Minta panitia mengganti PIN.'
    else 'PIN salah.' end, 'kode', case when a.id is not null and a.aktif and a.gagal < 10 then 'pin' else 'akses' end)
  from (select 1) x left join public.lo_akses a on a.token = coalesce(p_token, '');
$$;
revoke all on function public.lo_tolak(text) from public, anon, authenticated;

-- laga di lapangan & tanggal milik LO
create or replace function public.lo_laga_ids(a public.lo_akses) returns setof uuid
language sql stable security definer set search_path = public as $$
  select m.id from public.matches m join public.events e on e.id = m.event_id
   where a.peran = 'lapangan' and lower(trim(m.lapangan)) = lower(trim(a.lapangan))
     and ((m.hari = 1 and e.tgl_hari1 = a.tanggal) or (m.hari = 2 and e.tgl_hari2 = a.tanggal)
          or (m.hari = 3 and e.tgl_hari2 is not null and e.tgl_hari2 + 1 = a.tanggal));
$$;
revoke all on function public.lo_laga_ids(public.lo_akses) from public, anon, authenticated;

create or replace function public.lo_data_inti(a public.lo_akses) returns jsonb
language sql stable security definer set search_path = public as $$
  with ids as (select public.lo_laga_ids(a) id),
  ms as (select m.*, e.kompetisi, e.kota, e.kategori from public.matches m join ids on ids.id = m.id join public.events e on e.id = m.event_id),
  tm as (select distinct x tid from ms, unnest(array[ms.home_team_id, ms.away_team_id]) x where x is not null)
  select jsonb_build_object(
    'lo', jsonb_build_object('nama', a.nama, 'peran', a.peran, 'tanggal', a.tanggal, 'lapangan', a.lapangan,
                             'hari_ini', (now() at time zone 'Asia/Jakarta')::date),
    'matches', coalesce((select jsonb_agg(jsonb_build_object(
        'id', m.id, 'kode', m.kode, 'fase', m.fase, 'grup', m.grup, 'ronde', m.ronde, 'jam', m.jam, 'lapangan', m.lapangan,
        'event', m.kompetisi || coalesce(' ' || m.kota, '') || ' · ' || m.kategori, 'kategori', m.kategori,
        'home_team_id', m.home_team_id, 'away_team_id', m.away_team_id, 'home_label', m.home_label, 'away_label', m.away_label,
        'skor_home', m.skor_home, 'skor_away', m.skor_away, 'status', m.status,
        'glad_pemenang', m.glad_pemenang, 'glad_fase', m.glad_fase, 'glad_detik', m.glad_detik, 'glad_no', m.glad_no,
        'pen_home', m.pen_home, 'pen_away', m.pen_away, 'next_match_id', m.next_match_id) order by m.jam nulls last, m.kode) from ms m), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'nama', s.nama))
        from tm join public.teams t on t.id = tm.tid join public.schools s on s.id = t.school_id), '[]'::jsonb),
    'pemain', coalesce((select jsonb_agg(jsonb_build_object('team_id', p.team_id, 'no', p.no_punggung, 'nama', public.nama_publik(p.nama)) order by p.no_punggung)
        from public.players p join tm on tm.tid = p.team_id where p.status = 'disetujui' and p.no_punggung is not null), '[]'::jsonb),
    'goals', coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'match_id', g.match_id, 'team_id', g.team_id, 'jenis', g.jenis,
        'no', g.no_punggung, 'menit', g.menit, 'nama', public.nama_publik(p.nama)) order by g.menit nulls last, g.created_at)
        from public.goals g join ids on ids.id = g.match_id left join public.players p on p.id = g.player_id), '[]'::jsonb),
    'kartu', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'match_id', k.match_id, 'team_id', k.team_id, 'jenis', k.jenis,
        'no', k.no_punggung, 'menit', k.menit, 'nama', public.nama_publik(p.nama)) order by k.menit nulls last, k.created_at)
        from public.kartu k join ids on ids.id = k.match_id left join public.players p on p.id = k.player_id), '[]'::jsonb),
    'waktu', now());
$$;
revoke all on function public.lo_data_inti(public.lo_akses) from public, anon, authenticated;

-- Masuk / muat data panel LO
create or replace function public.lo_data(p_token text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a public.lo_akses := public.lo_cek(p_token, p_pin);
begin
  if a.id is null then return public.lo_tolak(p_token); end if;
  if a.peran = 'registrasi' then
    return jsonb_build_object('lo', jsonb_build_object('nama', a.nama, 'peran', a.peran, 'tanggal', a.tanggal,
      'hari_ini', (now() at time zone 'Asia/Jakarta')::date),
      'masuk', (select count(*) from public.checkins c where c.tanggal = a.tanggal),
      'masuk_saya', (select count(*) from public.checkins c where c.tanggal = a.tanggal and c.lo_id = a.id));
  end if;
  return public.lo_data_inti(a);
end $$;
revoke all on function public.lo_data(text, text) from public;
grant execute on function public.lo_data(text, text) to anon, authenticated;

-- Aksi LO lapangan: status laga, gol, kartu, Gladiator. Hanya laga di lapangannya, hanya pada tanggal tugasnya.
create or replace function public.lo_aksi(p_token text, p_pin text, p_aksi text, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a public.lo_akses := public.lo_cek(p_token, p_pin); mid uuid; m public.matches; tid uuid;
begin
  if a.id is null then return public.lo_tolak(p_token); end if;
  if a.peran <> 'lapangan' then raise exception 'Akses ini khusus registrasi.'; end if;
  if a.tanggal <> (now() at time zone 'Asia/Jakarta')::date then
    raise exception 'Akses ini untuk tanggal %. Skor hanya bisa diisi pada hari pertandingan.', to_char(a.tanggal, 'DD-MM-YYYY');
  end if;
  mid := case p_aksi
    when 'hapus_gol' then (select match_id from public.goals where id = (p->>'id')::uuid)
    when 'hapus_kartu' then (select match_id from public.kartu where id = (p->>'id')::uuid)
    else (p->>'match')::uuid end;
  if mid is null or mid not in (select public.lo_laga_ids(a)) then raise exception 'Laga ini bukan di lapangan Anda.'; end if;
  select * into m from public.matches where id = mid;
  tid := nullif(p->>'team', '')::uuid;
  if p_aksi in ('gol','hapus_gol','kartu','hapus_kartu','gladiator') and m.status = 'selesai' then
    raise exception 'Laga sudah selesai. Buka lagi laganya dulu bila ada koreksi.';
  end if;
  case p_aksi
    when 'status' then
      if p->>'status' not in ('terjadwal','berlangsung','selesai') then raise exception 'Status tidak dikenal.'; end if;
      if m.home_team_id is null or m.away_team_id is null then raise exception 'Tim laga ini belum ditentukan panitia.'; end if;
      update public.matches set status = p->>'status' where id = mid;
    when 'gol' then
      insert into public.goals (match_id, team_id, jenis, no_punggung, menit, lo_id)
      values (mid, tid, coalesce(nullif(p->>'jenis', ''), 'biasa'), nullif(p->>'no', '')::int, nullif(p->>'menit', '')::int, a.id);
    when 'hapus_gol' then delete from public.goals where id = (p->>'id')::uuid;
    when 'kartu' then
      insert into public.kartu (match_id, team_id, jenis, no_punggung, menit, lo_id)
      values (mid, tid, p->>'jenis', nullif(p->>'no', '')::int, nullif(p->>'menit', '')::int, a.id);
    when 'hapus_kartu' then delete from public.kartu where id = (p->>'id')::uuid;
    when 'gladiator' then
      update public.matches set glad_pemenang = nullif(p->>'pemenang', '')::uuid, glad_fase = nullif(p->>'fase', ''),
        glad_detik = nullif(p->>'detik', '')::int, glad_no = nullif(p->>'no', '')::int,
        pen_home = nullif(p->>'pen_home', '')::int, pen_away = nullif(p->>'pen_away', '')::int
      where id = mid;
    else raise exception 'Aksi tidak dikenal.';
  end case;
  return public.lo_data_inti(a);
end $$;
revoke all on function public.lo_aksi(text, text, text, jsonb) from public;
grant execute on function public.lo_aksi(text, text, text, jsonb) to anon, authenticated;

-- Scan ID card oleh LO registrasi (hanya pada tanggal tugasnya)
create or replace function public.lo_scan(p_token text, p_pin text, p_kode text, p_season int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a public.lo_akses := public.lo_cek(p_token, p_pin); r jsonb;
begin
  if a.id is null then return public.lo_tolak(p_token); end if;
  if a.peran <> 'registrasi' then raise exception 'Akses ini khusus petugas lapangan.'; end if;
  if a.tanggal <> (now() at time zone 'Asia/Jakarta')::date then
    raise exception 'Akses ini untuk tanggal %. Scan hanya bisa pada hari pertandingan.', to_char(a.tanggal, 'DD-MM-YYYY');
  end if;
  r := public.sfl_scan_inti(p_kode, true, p_season, a.id);
  if not (r->>'found')::boolean then return r; end if;
  return (r - 'foto_path' - 'logo_path' - 'tgl_lahir' - 'id' - 'team_id')
    || jsonb_build_object('foto_url', (select f.url from public.lo_foto f where f.path = r->>'foto_path' and f.exp > now()),
                          'ada_foto', r->>'foto_path' is not null,
                          'masuk_saya', (select count(*) from public.checkins c
                                          where c.tanggal = a.tanggal and c.lo_id = a.id));
end $$;
revoke all on function public.lo_scan(text, text, text, int) from public;
grant execute on function public.lo_scan(text, text, text, int) to anon, authenticated;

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
  -- batas 100 pemain tersimpan per akun
  if new.jenis = 'pemain' and (tg_op = 'INSERT' or old.jenis <> 'pemain')
     and (select count(*) from public.anggota a where a.school_id = new.school_id and a.jenis = 'pemain' and a.id <> new.id) >= 100 then
    raise exception 'Batas 100 pemain per akun sudah tercapai. Hapus pemain lama yang sudah tidak ikut.';
  end if;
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

-- =====================================================================
-- JADWAL & HASIL TIM SAYA (akun tim): kompetisi yang diikuti tim sekolah yang login,
-- termasuk yang belum ditampilkan di website. Nama pemain lawan disingkat; pemain sendiri lengkap.
-- =====================================================================
create or replace function public.tim_laga(p_season int default 2027) returns jsonb
language sql stable security definer set search_path = public as $$
  with saya as (select id from public.teams where school_id = auth.uid() and season = p_season),
  ev as (select e.* from public.events e where e.season = p_season
         and exists (select 1 from public.event_teams et where et.event_id = e.id and et.team_id in (select id from saya)))
  select jsonb_build_object(
    'saya', coalesce((select jsonb_agg(id) from saya), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object(
        'id', e.id, 'kompetisi', e.kompetisi, 'kota', e.kota, 'kategori', e.kategori, 'venue', e.venue,
        'tgl_hari1', e.tgl_hari1, 'tgl_hari2', e.tgl_hari2, 'jumlah_grup', e.jumlah_grup,
        'ukuran_gugur', e.ukuran_gugur, 'status', e.status)) from ev e), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(jsonb_build_object(
        'event_id', et.event_id, 'team_id', et.team_id, 'nama', s.nama, 'logo', s.logo_path, 'grup', et.grup,
        'seed', et.seed, 'peringkat_manual', et.peringkat_manual))
      from public.event_teams et join ev on ev.id = et.event_id
      join public.teams t on t.id = et.team_id join public.schools s on s.id = t.school_id), '[]'::jsonb),
    'matches', coalesce((select jsonb_agg(jsonb_build_object(
        'id', m.id, 'event_id', m.event_id, 'kode', m.kode, 'no_laga', m.no_laga, 'fase', m.fase, 'grup', m.grup,
        'ronde', m.ronde, 'posisi', m.posisi, 'hari', m.hari, 'jam', m.jam, 'lapangan', m.lapangan,
        'home_team_id', m.home_team_id, 'away_team_id', m.away_team_id, 'home_label', m.home_label, 'away_label', m.away_label,
        'skor_home', m.skor_home, 'skor_away', m.skor_away, 'status', m.status,
        'glad_pemenang', m.glad_pemenang, 'glad_fase', m.glad_fase, 'glad_detik', m.glad_detik, 'glad_no', m.glad_no,
        'pen_home', m.pen_home, 'pen_away', m.pen_away) order by m.hari, m.jam, m.no_laga)
      from public.matches m join ev on ev.id = m.event_id), '[]'::jsonb),
    'goals', coalesce((select jsonb_agg(jsonb_build_object(
        'match_id', g.match_id, 'team_id', g.team_id, 'jenis', g.jenis, 'no', g.no_punggung, 'menit', g.menit, 'player_id', g.player_id,
        'nama', case when g.team_id in (select id from saya) then p.nama else public.nama_publik(p.nama) end) order by g.menit nulls last, g.created_at)
      from public.goals g join public.matches m on m.id = g.match_id join ev on ev.id = m.event_id
      left join public.players p on p.id = g.player_id), '[]'::jsonb),
    'kartu', coalesce((select jsonb_agg(jsonb_build_object(
        'match_id', k.match_id, 'team_id', k.team_id, 'jenis', k.jenis, 'no', k.no_punggung, 'menit', k.menit, 'nama', p.nama))
      from public.kartu k join public.matches m on m.id = k.match_id join ev on ev.id = m.event_id
      left join public.players p on p.id = k.player_id where k.team_id in (select id from saya)), '[]'::jsonb),
    'waktu', now());
$$;
revoke all on function public.tim_laga(int) from public, anon;
grant execute on function public.tim_laga(int) to authenticated;

-- =====================================================================
-- PENGUMUMAN untuk Akun Tim (admin menulis, sekolah membaca yang ditujukan kepadanya)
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

-- =====================================================================
-- NOTIFIKASI EMAIL OTOMATIS ke sekolah (Resend via pg_net, kunci di Vault: resend_api_key)
-- =====================================================================
create extension if not exists pg_net with schema extensions;

create table if not exists public.notif_log (
  id            bigint generated always as identity primary key,
  created_at    timestamptz not null default now(),
  jenis         text not null,
  team_id       uuid,
  pengumuman_id uuid,
  school_id     uuid,
  email         text,
  subjek        text,
  status        text not null default 'dikirim',   -- dikirim | tanpa_kunci | tanpa_email | gagal
  request_id    bigint,
  catatan       text
);
create index if not exists notif_log_team_idx on public.notif_log(team_id, created_at desc);
create index if not exists notif_log_time_idx on public.notif_log(created_at desc);
alter table public.notif_log enable row level security;
drop policy if exists notif_log_admin on public.notif_log;
create policy notif_log_admin on public.notif_log for select using (public.is_admin());

alter table public.pengumuman add column if not exists email_terkirim_at timestamptz;
alter table public.pengumuman add column if not exists email_jumlah int;

-- "diubah" di pengumuman hanya bila isinya berubah (bukan saat email dikirim)
create or replace function public.pengumuman_touch() returns trigger language plpgsql as $$
begin
  if row(new.judul, new.isi, new.agenda_id, new.kategori, new.penting, new.sematkan, new.tampil)
     is distinct from row(old.judul, old.isi, old.agenda_id, old.kategori, old.penting, old.sematkan, old.tampil)
  then new.updated_at := now(); end if;
  return new;
end $$;

create or replace function public.sfl_esc(t text) returns text language sql immutable as $$
  select replace(replace(replace(replace(coalesce(t, ''), '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;')
$$;

-- Bingkai email bergaya SFL (biru + lime). p_isi sudah berupa HTML aman.
create or replace function public.sfl_email_html(p_kicker text, p_judul text, p_isi text, p_tombol text, p_url text)
returns text language sql immutable as $$
select '<!doctype html><html lang="id"><body style="margin:0;background:#eef2f9;font-family:Arial,Helvetica,sans-serif;color:#0d1b38">'
 || '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#eef2f9;padding:24px 12px"><tr><td align="center">'
 || '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px;background:#ffffff;border-radius:18px;overflow:hidden">'
 || '<tr><td style="background:#0b2547;padding:22px 24px;border-bottom:6px solid #d4ff1a">'
 || '<img src="https://sfliga.com/img/email-logo.png" width="48" height="48" alt="SFL" style="vertical-align:middle;border:0">'
 || '<span style="color:#ffffff;font-size:18px;font-weight:bold;vertical-align:middle;margin-left:10px">SFL Junior</span></td></tr>'
 || '<tr><td style="padding:26px 24px 8px">'
 || '<div style="font-size:12px;letter-spacing:1.5px;font-weight:bold;color:#1d5ad6;text-transform:uppercase">' || public.sfl_esc(p_kicker) || '</div>'
 || '<h1 style="margin:6px 0 12px;font-size:24px;line-height:1.2;color:#0b2547">' || public.sfl_esc(p_judul) || '</h1>'
 || '<div style="font-size:15px;line-height:1.6;color:#33415f">' || p_isi || '</div></td></tr>'
 || case when p_url is null then '' else
    '<tr><td style="padding:14px 24px 6px"><a href="' || public.sfl_esc(p_url) || '" style="display:inline-block;background:#d4ff1a;color:#0b2547;font-weight:bold;font-size:15px;text-decoration:none;padding:13px 22px;border-radius:12px">'
    || public.sfl_esc(p_tombol) || '</a></td></tr>' end
 || '<tr><td style="padding:22px 24px 26px;font-size:12px;line-height:1.6;color:#7586a8;border-top:1px solid #e3e9f4">'
 || 'Email ini dikirim otomatis oleh sistem SFL, mohon tidak dibalas. Pertanyaan: <a href="https://sfliga.com/faq/" style="color:#1d5ad6">sfliga.com/faq</a> · Instagram <a href="https://instagram.com/sfl.junior" style="color:#1d5ad6">@sfl.junior</a>'
 || '</td></tr></table></td></tr></table></body></html>'
$$;

create or replace function public.sfl_resend_key() returns text
language plpgsql stable security definer set search_path = public as $$
declare k text;
begin
  begin
    execute 'select decrypted_secret from vault.decrypted_secrets where name = ''resend_api_key'' limit 1' into k;
  exception when others then k := null; end;
  return nullif(trim(k), '');
end $$;
revoke all on function public.sfl_resend_key() from public, anon, authenticated;

create or replace function public.sfl_email_sekolah(p_school uuid) returns text
language sql stable security definer set search_path = public as $$
  select coalesce(nullif(trim(s.email), ''), u.email::text)
  from public.schools s left join auth.users u on u.id = s.id where s.id = p_school
$$;
revoke all on function public.sfl_email_sekolah(uuid) from public, anon, authenticated;

-- Kirim satu email ke satu sekolah. Tidak pernah menggagalkan proses yang memanggilnya.
create or replace function public.sfl_kirim(p_jenis text, p_school uuid, p_subjek text, p_html text, p_team uuid default null, p_peng uuid default null)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare k text; em text; rid bigint;
begin
  em := public.sfl_email_sekolah(p_school);
  if em is null then
    insert into notif_log(jenis, team_id, pengumuman_id, school_id, subjek, status) values (p_jenis, p_team, p_peng, p_school, p_subjek, 'tanpa_email');
    return;
  end if;
  k := public.sfl_resend_key();
  if k is null then
    insert into notif_log(jenis, team_id, pengumuman_id, school_id, email, subjek, status) values (p_jenis, p_team, p_peng, p_school, em, p_subjek, 'tanpa_kunci');
    return;
  end if;
  begin
    select net.http_post(
      url := 'https://api.resend.com/emails',
      body := jsonb_build_object('from', 'SFL Junior <noreply@sfliga.com>', 'to', jsonb_build_array(em), 'subject', p_subjek, 'html', p_html),
      headers := jsonb_build_object('Authorization', 'Bearer ' || k, 'Content-Type', 'application/json')
    ) into rid;
    insert into notif_log(jenis, team_id, pengumuman_id, school_id, email, subjek, status, request_id) values (p_jenis, p_team, p_peng, p_school, em, p_subjek, 'dikirim', rid);
  exception when others then
    insert into notif_log(jenis, team_id, pengumuman_id, school_id, email, subjek, status, catatan) values (p_jenis, p_team, p_peng, p_school, em, p_subjek, 'gagal', sqlerrm);
  end;
end $$;
revoke all on function public.sfl_kirim(text, uuid, text, text, uuid, uuid) from public, anon, authenticated;

-- Email otomatis saat status tim berubah
create or replace function public.teams_notif() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  ev text; sek text; tim text; url text := 'https://sfliga.com/portal/#tim/' || new.id;
  jenis text; kick text; jud text; isi text; tombol text; sub text;
begin
  select a.nama into ev from agenda a where a.id = new.agenda_id;
  ev := coalesce(ev, new.kompetisi || ' ' || new.kota);
  select s.nama into sek from schools s where s.id = new.school_id;
  tim := 'Tim ' || new.kategori || ' · ' || ev;

  if new.status is distinct from old.status then
    if new.status = 'diajukan' then
      jenis := 'diajukan'; kick := 'Data diterima'; jud := 'Pendaftaran timmu sedang diperiksa';
      isi := 'Halo <b>' || sfl_esc(sek) || '</b>, data <b>' || sfl_esc(tim) || '</b> sudah kami terima dan sedang diperiksa panitia. '
          || 'Kami kabari lagi lewat email setelah selesai diperiksa.';
      tombol := 'Lihat status tim';
    elsif new.status = 'disetujui' and new.status_bayar = 'lunas' then
      jenis := 'siap_main';
    elsif new.status = 'disetujui' then
      jenis := 'disetujui'; kick := 'Tim disetujui'; jud := 'Selamat, timmu disetujui! 🎉';
      isi := 'Data <b>' || sfl_esc(tim) || '</b> (' || sfl_esc(sek) || ') sudah <b>disetujui</b> panitia.<br><br>'
          || '<b>Langkah berikutnya:</b> transfer biaya pendaftaran ke rekening resmi SFL, lalu upload bukti transfer di halaman tim. '
          || 'Setelah pembayaran dicek, tim siap main dan ID card bisa diunduh.';
      tombol := 'Upload bukti transfer';
    elsif new.status = 'perlu_perbaikan' then
      jenis := 'perlu_perbaikan'; kick := 'Perlu perbaikan'; jud := 'Ada data tim yang perlu diperbaiki';
      isi := 'Panitia sudah memeriksa <b>' || sfl_esc(tim) || '</b> (' || sfl_esc(sek) || ') dan ada yang perlu diperbaiki:'
          || '<div style="margin:12px 0;padding:12px 14px;background:#fff1f7;border-left:4px solid #e2559f;border-radius:8px">'
          || coalesce(nullif(sfl_esc(new.catatan_admin), ''), 'Lihat catatan panitia di halaman tim.') || '</div>'
          || 'Perbaiki datanya, lalu tekan <b>Ajukan verifikasi</b> lagi di halaman tim.';
      tombol := 'Perbaiki data tim';
    end if;
  end if;

  if jenis is null and new.status_bayar is distinct from old.status_bayar then
    if new.status_bayar = 'lunas' and new.status = 'disetujui' then
      jenis := 'siap_main';
    elsif new.status_bayar = 'lunas' then
      jenis := 'bayar_diterima'; kick := 'Pembayaran diterima'; jud := 'Pembayaran timmu sudah kami terima';
      isi := 'Pembayaran <b>' || sfl_esc(tim) || '</b> (' || sfl_esc(sek) || ') sudah diterima. Data tim masih menunggu verifikasi panitia.';
      tombol := 'Lihat status tim';
    elsif new.status_bayar = 'ditolak' then
      jenis := 'bayar_ditolak'; kick := 'Bukti bayar ditolak'; jud := 'Bukti transfer belum bisa diterima';
      isi := 'Bukti transfer untuk <b>' || sfl_esc(tim) || '</b> (' || sfl_esc(sek) || ') belum bisa diterima panitia, misalnya karena tidak terbaca atau nominalnya tidak sesuai.'
          || coalesce('<div style="margin:12px 0;padding:12px 14px;background:#fff1f7;border-left:4px solid #e2559f;border-radius:8px">' || nullif(sfl_esc(new.catatan_admin), '') || '</div>', '<br><br>')
          || 'Silakan upload ulang bukti transfer yang benar di halaman tim.';
      tombol := 'Upload ulang bukti';
    end if;
  end if;

  if jenis = 'siap_main' then
    kick := 'Siap main'; jud := 'Timmu siap main! ⚽'; url := 'https://sfliga.com/portal/#idcard';
    isi := 'Pendaftaran <b>' || sfl_esc(tim) || '</b> (' || sfl_esc(sek) || ') sudah <b>lengkap & lunas</b>. Sampai jumpa di lapangan!<br><br>'
        || 'ID card pemain & official sudah bisa diunduh di menu <b>ID card</b>. Boleh dicetak, boleh juga disimpan di HP. '
        || 'Tunjukkan QR-nya di meja registrasi pada hari pertandingan.';
    tombol := 'Lihat ID card';
  end if;

  if jenis is not null then
    sub := jud || ' · SFL Junior';
    perform sfl_kirim(jenis, new.school_id, sub, sfl_email_html(kick, jud, isi, tombol, url), new.id, null);
  end if;
  return null;
exception when others then
  return null;   -- email tidak boleh menggagalkan perubahan status tim
end $$;
drop trigger if exists teams_notif on public.teams;
create trigger teams_notif after update of status, status_bayar on public.teams
  for each row execute function public.teams_notif();

-- Admin: kirim pengumuman ke email sekolah tujuan (aturan tujuan sama dengan di Akun Tim)
create or replace function public.kirim_pengumuman_email(p_id uuid, p_ulang boolean default false)
returns int language plpgsql security definer set search_path = public, extensions as $$
declare r pengumuman; k text; n int := 0; batch jsonb := '[]'::jsonb; rid bigint; s record; isi text;
begin
  if not public.is_admin() then raise exception 'Khusus admin'; end if;
  select * into r from pengumuman where id = p_id;
  if r.id is null then raise exception 'Pengumuman tidak ditemukan'; end if;
  if not r.tampil then raise exception 'Pengumuman masih disembunyikan. Tampilkan dulu sebelum dikirim ke email.'; end if;
  if r.email_terkirim_at is not null and not p_ulang then raise exception 'Pengumuman ini sudah pernah dikirim ke email.'; end if;
  k := public.sfl_resend_key();
  if k is null then raise exception 'Kunci email (resend_api_key) belum disimpan di Supabase Vault.'; end if;
  isi := replace(sfl_esc(r.isi), E'\n', '<br>');
  for s in
    select sc.id, public.sfl_email_sekolah(sc.id) as em from schools sc
    where (r.agenda_id is null and r.kategori is null)
       or exists (select 1 from teams t where t.school_id = sc.id and t.season = r.season
                  and (r.agenda_id is null or t.agenda_id = r.agenda_id) and (r.kategori is null or t.kategori = r.kategori))
  loop
    if s.em is null then continue; end if;
    n := n + 1;
    batch := batch || jsonb_build_object('from', 'SFL Junior <noreply@sfliga.com>', 'to', jsonb_build_array(s.em),
      'subject', r.judul || ' · SFL Junior',
      'html', sfl_email_html(case when r.penting then 'Pengumuman penting' else 'Pengumuman' end, r.judul, isi, 'Buka Akun Tim', 'https://sfliga.com/portal/#info'));
    insert into notif_log(jenis, pengumuman_id, school_id, email, subjek, status)
      values ('pengumuman', r.id, s.id, s.em, r.judul, 'dikirim');
    -- Resend menerima maks 100 email per permintaan
    if jsonb_array_length(batch) = 100 then
      select net.http_post(url := 'https://api.resend.com/emails/batch', body := batch,
        headers := jsonb_build_object('Authorization', 'Bearer ' || k, 'Content-Type', 'application/json')) into rid;
      batch := '[]'::jsonb;
    end if;
  end loop;
  if jsonb_array_length(batch) > 0 then
    select net.http_post(url := 'https://api.resend.com/emails/batch', body := batch,
      headers := jsonb_build_object('Authorization', 'Bearer ' || k, 'Content-Type', 'application/json')) into rid;
  end if;
  update pengumuman set email_terkirim_at = now(), email_jumlah = n where id = p_id;
  return n;
end $$;
revoke all on function public.kirim_pengumuman_email(uuid, boolean) from public, anon;
grant execute on function public.kirim_pengumuman_email(uuid, boolean) to authenticated;

-- Admin: cek apakah kunci email sudah terpasang (tanpa membuka isinya)
create or replace function public.notif_siap() returns boolean
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then return null; end if;
  return public.sfl_resend_key() is not null;
end $$;
grant execute on function public.notif_siap() to authenticated;
