-- =====================================================================
-- PATCH: PANEL LO (petugas lapangan & registrasi), kartu kuning/merah.
-- Jalankan SEKALI di Supabase → SQL Editor → New query → Run.
-- Aman dijalankan ulang; tidak ada data yang dihapus. Sudah termasuk di schema.sql.
-- =====================================================================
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
