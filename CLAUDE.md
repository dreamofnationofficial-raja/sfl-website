# Panduan kerja repo sfl-website (untuk Claude)

Website resmi SFL (Student Football League) di **sfliga.com**. Setiap push ke branch `main` otomatis dipublish Netlify (~1 menit). Pemilik tidak membuka Netlify/GitHub sendiri: Claude yang mengedit, menguji, dan push.

## Struktur
- `index.html` — halaman utama, satu file. Isi diatur dari blok `CONFIG` dan `SFL` di `<script>` ("EDIT DI SINI"). Gambar (logo, piala hero `#plate`, foto juara) tertanam base64 → edit pakai skrip Python, jangan baca/tulis ulang file utuh.
- Header (hero): maskot SFL Seagel & Tuzuu (`img/maskot/*.webp`, pose berganti seperti GIF, diketuk = melompat + konfeti; fungsi JS `celebrate()`), tombol kompetisi `.orbit` + fungsi `place()`. Bingkai = SVG di `.ring` (pita berputar biru Seagel → lime Tuzuu, piringan bergaris lapangan); latar cahaya biru/lime + gelembung (`#sparks`). Grand Champions memakai lencana bintang emas `.gcmark`, bukan foto piala (piala perisai di poster = piala Regional).
- Gaya mengikuti desain sosmed SFL Junior: biru SFL, lime `--gold`, gradasi pink-peach `--grad`, emas `--gc` khusus Grand Champions; font judul Bagel Fat One, label Archivo Black, isi Archivo (semua halaman, termasuk portal & admin). Wilayah: **Jabodeta** (tanpa Bekasi).
- `portal/` — portal sekolah (sfliga.com/portal). `portal/config.js` = kunci Supabase (publishable, aman publik), batas umur, jumlah pemain, biaya, rekening, WA panitia. `portal/lib.js` & `portal/portal.css` dipakai bersama dengan admin.
- `admin/` — **satu Panel Admin** (sfliga.com/admin): satu login, lima tab (Pendaftaran, Registrasi, Pertandingan, Daftar Tunggu, Petugas LO). `admin/index.html` hanya bingkai panel (login + tab); tiap tab = modul di `admin/<nama>/` yang dimuat di dalam panel (iframe). Modul yang dibuka langsung otomatis diarahkan ke panel. Menu baru: tambah di array `MENU` di `admin/index.html`.
- `admin/pendaftaran/` — verifikasi pemain & official, pembayaran, export CSV, cetak ID card ber-QR (QR = `sfliga.com/cek/#<qr_token>`).
- `admin/registrasi/` — meja registrasi venue: scan QR pakai kamera HP (BarcodeDetector, cadangan `portal/vendor/jsQR.min.js`), RPC `sfl_scan` (khusus admin) mencatat tabel `checkins`. `cek/` = halaman yang terbuka bila QR discan kamera biasa (orang luar hanya lihat "Khusus panitia").
- **Akun Tim** (`/portal/`, tombol "Masuk / Daftar akun" di beranda): sekolah/SSB menyimpan pemain & pelatih di menu **Pemain saya** (tabel `anggota`, milik akun; `players/officials.anggota_id` menaut tanpa FK karena `players_guard`). Halaman tim: "Ambil dari Pemain saya"; pemain baru di tim otomatis masuk Pemain saya. Admin melihat semua akun di Pendaftaran → "Semua akun tim" (`#akun`). **Kalender event** (tabel `agenda`: status segera/buka/tutup/undangan/selesai, kuota per kategori, batas daftar): sekolah menekan "Ikut" di akun, tim tertaut `teams.agenda_id` (boleh beberapa event semusim, satu tim per kategori per event; `teams_guard` cek buka/kuota/batas). Admin kelola di Pendaftaran → "Kalender event" (`#event`). Status pendaftaran 5 langkah: Lengkap → Diajukan → Disetujui → Lunas → Siap main. Menu akun **Jadwal & hasil** (`#jadwal`, RPC `tim_laga` khusus tim milik akun: jadwal, skor live, klasemen, pencetak gol). Desain ID card fisik (depan+belakang, 54×85,6 mm, A4 3×3 bolak-balik sisi panjang) ada di `portal/idcard.js` (`SFLCARD`), dua desain: lanskap ceria ala KTP (default, `CFG.idcardDesain`; belakang = maskot memegang papan QR) & potret; hanya sekolah yang mengunduh/mencetak (admin TIDAK mencetak); kartu berlaku satu musim, tanpa nama event.
- Data pemain & official **disimpan lintas musim**: portal punya tombol "Ambil dari data sebelumnya" (baris baru per musim, file dokumen dipakai bersama, `asal_player_id`). Jangan hapus file storage yang masih dirujuk baris lain. Portal & admin menampilkan musim `CFG.season` saja.
- `admin/pertandingan/` — modul Pertandingan & Bagan: kompetisi per kota/kategori, jadwal otomatis, input skor via nomor punggung, Gladiator, klasemen, bagan, top skor, cetak DSP. Panduan admin: `docs/PANDUAN-PERTANDINGAN.md`.
- `admin/lo/` + `lo/` — petugas LO tanpa akun: admin membuat **link + PIN** per petugas per tanggal (tabel `lo_akses`). `sfliga.com/lo/#<token>` = panel LO Lapangan (skor, gol, kartu, Gladiator di lapangannya) atau LO Registrasi (scan). Semua lewat RPC `lo_data` / `lo_aksi` / `lo_scan` (security definer, cek token+PIN+tanggal). Foto layar scan LO = tautan bertanda tangan di `lo_foto` yang disiapkan admin. Kartu kuning/merah di tabel `kartu`.
- `admin/waiting/` — daftar tunggu (waiting list) dari formulir halaman utama; data di tabel `waiting_list` (publik hanya bisa mengirim, admin yang membaca).
- Sekolah peserta SFL (alumni) di halaman utama: isi `SFL.peserta` di `index.html` (nama, logo opsional); bagian tersembunyi selama kosong.
- `portal/match-lib.js` — logika klasemen (poin → head-to-head → SG → gol → Gladiator), undian grup, jadwal, bagan. Dipakai admin & `index.html`.
- Website membaca hasil live lewat RPC `sfl_public` (hanya kompetisi yang dicentang tampil; nama pemain disingkat). Tanpa data live, bagan contoh tetap tampil.
- `supabase/schema.sql` — database + RLS + storage. Perubahan skema: edit file ini (harus idempotent), lalu minta pemilik menjalankannya di Supabase → SQL Editor. Claude tidak punya akses langsung ke Supabase.
- `docs/SETUP-PORTAL.md` — panduan setup Supabase.

## Aturan
- Bahasa ke pemilik: Indonesia santai-profesional. Jelaskan hasil, bukan langkah teknis.
- Sebelum push: render halaman di Chrome headless (desktop 1366px & HP 390px), cek tidak ada error console dan tidak ada scroll horizontal.
- Perubahan kecil (teks, angka, gambar) → langsung push ke `main`. Perubahan besar (tata letak, fitur baru) → tunjukkan screenshot dulu.
- Jangan pernah commit: service_role/secret key Supabase, password, data pribadi pemain/sekolah.
- Data anak dilindungi (UU PDP): jangan melonggarkan RLS atau membuat bucket `dokumen` publik.
- Rollback darurat: Netlify → Deploys → deploy lama → Publish deploy, atau `git revert` lalu push.
- Commit message dalam bahasa Indonesia, singkat.
