-- Patch: Kalender event & status pendaftaran (Akun Tim). Aman dijalankan berulang; tidak menghapus data.
-- Tim yang sudah ada ditautkan ke event Regional Series kotanya.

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
