# Setup Portal SFL (sekali saja, ±20 menit)

Portal sekolah: **sfliga.com/portal** · Panel admin: **sfliga.com/admin**
Selama langkah ini belum selesai, kedua halaman hanya menampilkan "Portal belum aktif".

## 1. Bikin project Supabase (gratis)
1. Buka **supabase.com** → Start your project → daftar (boleh pakai akun GitHub).
2. **New project**:
   - Name: `sfl-portal`
   - Database password: buat yang kuat, **simpan di tempat aman** (jangan kirim ke siapa pun)
   - Region: **Southeast Asia (Singapore)**
3. Tunggu ±2 menit sampai project siap.

## 2. Pasang database
1. Menu kiri **SQL Editor** → **New query**.
2. Buka file `supabase/schema.sql` di repo ini, copy **semua** isinya, tempel, klik **Run**.
3. Harus muncul "Success". Kalau error, screenshot dan kirim ke Claude.

## 2b. Update database (setiap ada fitur baru)
Jalankan ulang **seluruh** isi `supabase/schema.sql` di SQL Editor (aman diulang). Contoh: modul Pertandingan & Bagan (Nov 2026) menambah tabel `events`, `event_teams`, `matches`, `goals` dan fungsi `sfl_public`.

## 3. Atur login
**Authentication → URL Configuration**
- Site URL: `https://sfliga.com/portal/`
- Redirect URLs: tambahkan `https://sfliga.com/portal/`

**Authentication → Providers (Sign In / Providers) → Email**
- Tahap uji coba: matikan **Confirm email** supaya akun langsung aktif.
- Sebelum pendaftaran dibuka (Januari): pasang email pengirim sendiri (lihat langkah 6) lalu nyalakan lagi **Confirm email**.

## 4. Bikin akun admin (2–4 orang)
1. **Authentication → Users → Add user → Create new user** → isi email + password admin, centang *Auto Confirm User*.
2. **SQL Editor** → jalankan (ganti email & nama, ulangi per admin):
   ```sql
   insert into public.admins (user_id, nama)
   select id, 'Nama Admin' from auth.users where email = 'admin@contoh.com'
   on conflict do nothing;
   ```

## 5. Kirim 2 kunci ke Claude
**Project Settings → API** (atau *Data API*):
- **Project URL** (contoh `https://abcd.supabase.co`)
- **anon / public key** (atau *publishable key*)

Dua nilai ini memang dirancang untuk ditaruh di website, aman dikirim lewat chat.
⚠️ **JANGAN** kirim `service_role` / *secret key* dan password database ke siapa pun.

Claude akan memasukkannya ke `portal/config.js` beserta biaya, rekening, dan nomor WA panitia, lalu portal langsung aktif.

## 6. Sebelum pendaftaran dibuka (Januari 2027)
- **Email pengirim sendiri (wajib)**: email bawaan Supabase sangat terbatas dan tidak untuk publik, jadi sekolah bisa tidak menerima email verifikasi/reset password. Pasang SMTP gratis (mis. Brevo atau Resend) dengan alamat seperti `no-reply@sfliga.com`: **Authentication → Emails → SMTP Settings**.
- **Paket**: project gratis otomatis "tidur" jika tidak dipakai ±1 minggu dan kuota file 1 GB. Untuk musim pendaftaran, naikkan ke **Pro (±US$25/bulan)** selama bulan aktif.
- Uji coba dulu dengan 2–3 sekolah yang dikenal sebelum dibuka ke publik.

## Catatan data anak (UU PDP)
- Dokumen tersimpan privat; sekolah hanya bisa melihat datanya sendiri, admin bisa melihat semua.
- Hapus dokumen setelah musim selesai (minta Claude buatkan skrip pembersihan).
- Konfirmasi kebijakan privasi & persetujuan orang tua ke konsultan hukum.
