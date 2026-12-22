-- =====================================================================
-- PATCH: Notifikasi email otomatis ke sekolah (lewat Resend, dari noreply@sfliga.com)
--  * Status tim berubah (diajukan, disetujui, perlu perbaikan, pembayaran lunas/ditolak)
--    → sekolah otomatis menerima email.
--  * Pengumuman: admin menekan "Kirim ke email sekolah" → email ke sekolah tujuan.
-- Kunci API Resend disimpan di Supabase Vault dengan nama: resend_api_key
-- (tidak pernah ditulis di file ini / di website). Tanpa kunci, sistem hanya mencatat log.
-- Aman dijalankan ulang (idempotent). Tidak menghapus data.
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
