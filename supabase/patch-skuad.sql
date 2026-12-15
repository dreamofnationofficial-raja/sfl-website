-- =====================================================================
-- SKUAD KHUSUS PER KOMPETISI (mis. Grand Champions). Aman dijalankan berulang.
-- =====================================================================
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
