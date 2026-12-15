-- =====================================================================
-- QR ID CARD, OFFICIAL TIM, REGISTRASI (CHECK-IN) & DATA PEMAIN TERSIMPAN
-- Aman dijalankan berulang. Tidak menghapus data apa pun.
-- =====================================================================

-- ---------- PEMAIN: token QR + asal data (pemain lama yang dipakai lagi) ----------
-- kolom baru langsung terisi token acak untuk setiap pemain yang sudah ada
alter table public.players add column if not exists qr_token text not null default replace(gen_random_uuid()::text, '-', '');
create unique index if not exists players_qr_uq on public.players(qr_token);
alter table public.players add column if not exists asal_player_id uuid references public.players on delete set null;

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
