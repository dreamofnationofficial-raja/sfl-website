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
  -- admin, atau kunci induk (service_role: skrip pemeliharaan/pengujian di server) → tidak dibatasi
  if public.is_admin() or auth.role() = 'service_role' then return new; end if;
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
      if (select logo_path from public.schools where id = new.school_id) is null then
        raise exception 'Upload logo sekolah dulu (bagian Profil sekolah di halaman utama portal).';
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
    new.qr_token := old.qr_token; new.asal_player_id := old.asal_player_id;
  else
    new.kode_id := null; new.qr_token := replace(gen_random_uuid()::text, '-', '');
    if new.asal_player_id is not null and not exists
       (select 1 from public.players x where x.id = new.asal_player_id and x.school_id = auth.uid()) then
      new.asal_player_id := null;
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
    new.qr_token := old.qr_token; new.asal_official_id := old.asal_official_id;
  else
    new.kode_id := null; new.qr_token := replace(gen_random_uuid()::text, '-', '');
    if new.asal_official_id is not null and not exists
       (select 1 from public.officials x where x.id = new.asal_official_id and x.school_id = auth.uid()) then
      new.asal_official_id := null;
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
create or replace function public.sfl_scan(p_kode text, p_catat boolean default true, p_season int default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  k text := regexp_replace(trim(coalesce(p_kode, '')), '^.*[#/=]', '');
  pl public.players; ofc public.officials; t public.teams; s public.schools;
  jenis text; st text; alasan text[] := '{}'; jadwal text[]; prev timestamptz; baru timestamptz; nmain int;
  hari date := (now() at time zone 'Asia/Jakarta')::date;
begin
  if not (public.is_admin() or auth.role() = 'service_role') then raise exception 'Khusus panitia SFL.'; end if;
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
    insert into public.checkins (tanggal, player_id, official_id, team_id)
    values (hari, pl.id, ofc.id, t.id) returning created_at into baru;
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
revoke all on function public.sfl_scan(text, boolean, int) from public, anon;
grant execute on function public.sfl_scan(text, boolean, int) to authenticated;
