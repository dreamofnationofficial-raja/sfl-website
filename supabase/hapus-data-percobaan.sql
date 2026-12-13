-- =====================================================================
-- HAPUS DATA PERCOBAAN SFL (sekali jalan, sebelum pendaftaran resmi dibuka)
-- Menghapus: semua kompetisi/jadwal/skor/gol, semua akun sekolah + tim + pemain,
--            dan isian daftar tunggu yang bertanda "tes".
-- TIDAK menghapus: akun admin dan pengaturan database.
-- ⚠ JANGAN dijalankan setelah sekolah asli mulai mendaftar.
-- =====================================================================

-- LANGKAH 1 — CEK DULU (jalankan blok ini saja, pastikan isinya memang percobaan semua)
select s.nama as sekolah, s.email, s.created_at::date as dibuat,
       (select count(*) from public.teams t where t.school_id = s.id) as tim,
       (select count(*) from public.players p where p.school_id = s.id) as pemain
from public.schools s order by s.created_at;
select nama_sekolah, kota, catatan, created_at::date from public.waiting_list order by created_at;
select kompetisi, kota, kategori, (select count(*) from public.matches m where m.event_id = e.id) as laga
from public.events e;

-- LANGKAH 2 — HAPUS (blok kedua, jalankan setelah yakin)
-- begin;
-- delete from public.events;                                   -- kompetisi, jadwal, skor, gol, Gladiator
-- delete from public.waiting_list where catatan ilike '%tes%' or nama_sekolah ilike '%tes%';  -- isian percobaan daftar tunggu (yang asli tetap)
-- delete from auth.users u                                     -- akun sekolah → sekolah, tim, pemain ikut terhapus
--   where exists (select 1 from public.schools s where s.id = u.id)
--     and not exists (select 1 from public.admins a where a.user_id = u.id);
-- delete from auth.users where email like 'claude-tes-%@sfliga.com';  -- akun uji Claude (termasuk admin uji)
-- alter sequence public.player_kode_seq restart with 1;        -- nomor ID card mulai lagi dari 0001
-- commit;

-- LANGKAH 3 — FILE DOKUMEN (foto, akta, rapor, bukti bayar)
-- Supabase tidak mengizinkan hapus file lewat SQL. Hapus lewat menu:
-- Storage → bucket "dokumen" → centang semua folder → Delete.
