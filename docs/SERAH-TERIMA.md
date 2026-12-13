# Serah-terima: melanjutkan kerja sfl-website (untuk AI/developer baru)

Baca file ini dulu, lalu `CLAUDE.md` (aturan kerja). Status per 8 Des 2026.

## 1. Gambaran singkat
- Website resmi **SFL (Student Football League)**: liga sepak bola antar-SD (U-8, U-10, U-12), Jabodetabek. Domain **sfliga.com**.
- Hosting **Netlify**, auto-deploy dari branch `main` repo `dreamofnationofficial-raja/sfl-website` (~1 menit). Tidak ada build step: HTML/CSS/JS statis.
- Database & login: **Supabase** (project `sfl-portal`). Kunci di `portal/config.js` adalah *publishable key* (aman publik). Kunci `service_role` TIDAK ada di repo dan tidak boleh ditaruh di repo.
- Pemilik bukan programmer: jelaskan hasil, bukan langkah teknis. Bahasa Indonesia santai-profesional.

## 2. Peta file
| Bagian | File |
|---|---|
| Halaman utama | `index.html` (satu file, gambar base64 tertanam → edit pakai skrip/replace kecil, jangan tulis ulang utuh). Isi diatur di blok `CONFIG` dan `SFL` ("EDIT DI SINI"). |
| Header/hero | `img/hero/medali.webp`, `img/hero/judul.webp` (lapisan judul yang menonjol saat disorot/diketuk), `img/hero/piala.webp` (dipakai di bagan). CSS `.t3d`, `.orbit`, fungsi JS `place()`. |
| Logo sekolah alumni | `img/sekolah/*.webp`, daftar di `SFL.peserta` |
| Portal sekolah | `portal/` (daftar, data pemain, upload logo & dokumen). `portal/config.js` = batas umur, jumlah pemain, biaya, rekening, WA. |
| Admin | `admin/` (verifikasi, pembayaran, CSV, ID card), `admin/pertandingan/` (jadwal, skor, klasemen, bagan, top skor, DSP), `admin/waiting/` (daftar tunggu) |
| Logika pertandingan | `portal/match-lib.js` (`window.SFLM`): klasemen poin → head-to-head → selisih gol → gol → Gladiator; undian grup; jadwal; bagan |
| Database | `supabase/schema.sql` (idempotent, RLS, trigger, RPC publik `sfl_public`) |
| Panduan | `docs/PANDUAN-PERTANDINGAN.md`, `docs/SETUP-PORTAL.md` |

## 3. Cara kerja yang wajib
1. Ubah skema database → edit `supabase/schema.sql` (harus bisa dijalankan ulang), lalu **minta pemilik menjalankan** di Supabase → SQL Editor. AI tidak punya akses langsung ke Supabase.
2. Sebelum push: cek tampilan di desktop (1366px) dan HP (390px), tidak ada error console, tidak ada scroll horizontal.
3. Perubahan kecil (teks/angka/gambar) → langsung push ke `main`. Perubahan besar (tata letak/fitur baru) → tunjukkan screenshot ke pemilik dulu.
4. Data anak dilindungi (UU PDP): jangan longgarkan RLS, bucket `dokumen` tetap privat, jangan commit data pribadi/password/secret key.
5. Commit message bahasa Indonesia, singkat.
6. Rollback: `git revert` lalu push, atau Netlify → Deploys → publish deploy lama.

## 4. Sudah selesai & tayang
- Portal pendaftaran sekolah + upload logo sekolah (wajib sebelum tim diajukan).
- Admin verifikasi & pembayaran (tombol Setujui/Lunas menampilkan status + bisa dibatalkan).
- Modul Pertandingan & Bagan: fase grup + gugur, jumlah tim fleksibel (min 8), kompetisi 1 atau 2 hari, input skor via nomor punggung, Gladiator & adu penalti sudden death (gol Gladiator tidak dihitung top skor), klasemen & bagan live di sfliga.com, cetak DSP (per laga).
- Daftar tunggu dari halaman utama → tabel `waiting_list` + halaman admin.
- Bagian "Sekolah yang pernah bertanding di SFL" (13 sekolah).
- Config: IG `@sfleaguee`, biaya Rp1.500.000 per tim, 14–15 pemain per tim, batas lahir U-8 2018, U-10 2016, U-12 2014.
- Header baru: medali bersih, judul terpisah yang menonjol saat disorot, 4 tombol kompetisi emas mengkilap (di HP tersusun 2×2 di bawah medali).

## 5. Masih ditahan (tunggu keputusan pemilik)
1. **DSP**: per turnamen, per laga (sekarang), atau per laga khusus final.
2. Admin uji modul Pertandingan pakai kompetisi percobaan, lalu dihapus.
3. **Sebelum pendaftaran dibuka**: jalankan `supabase/hapus-data-percobaan.sql` (langkah 2 masih dikomentari) + kosongkan file di bucket `dokumen` dan `logo` lewat UI Supabase.
4. Format grup final (8/12/16 tim).
5. Regulasi resmi SFL 2027.
6. Uji formulir daftar tunggu (isi "SD Tes…", cek menu Tunggu).
7. Logo: file asli SD Al Jannah, logo SD Islam Ruhama tanpa kotak hijau, konfirmasi nama "Al Wildan 4 Jakarta".
8. Nomor WA panitia & rekening → isi `waPanitia` dan `rekening` di `portal/config.js`.
9. Belum dikonfirmasi: biaya per tim = per kategori?; batas lahir = lahir pada/sesudah 1 Januari tahun itu.

Konten Instagram: diparkir, jangan diangkat kecuali pemilik minta.
