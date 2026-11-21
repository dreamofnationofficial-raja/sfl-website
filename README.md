# SFL — Student Football League · sfliga.com

Website resmi SFL. Satu file `index.html`, di-host di Netlify, domain sfliga.com (Hostinger).

## Cara kerja
- Setiap perubahan yang masuk ke branch `main` otomatis dipublish Netlify ke sfliga.com (sekitar 1 menit).
- Isi website diatur dari blok `CONFIG` dan `SFL` di bagian `<script>` file `index.html` (cari tulisan "EDIT DI SINI").
- Kalau ada update yang bermasalah: Netlify → Deploys → pilih deploy lama yang benar → **Publish deploy** (rollback).

## Portal sekolah & admin
- `portal/` — portal sekolah (sfliga.com/portal): akun, tim, pemain, dokumen, bukti bayar.
- `admin/` — panel admin (sfliga.com/admin): verifikasi, pembayaran, export CSV, cetak ID card.
- `admin/pertandingan/` — jadwal, skor, Gladiator, klasemen, bagan, top skor, DSP (panduan: `docs/PANDUAN-PERTANDINGAN.md`).
- `portal/config.js` — pengaturan (kunci Supabase, batas umur, jumlah pemain, biaya, rekening).
- `supabase/schema.sql` — database & aturan keamanan. Setup: lihat `docs/SETUP-PORTAL.md`.

## Catatan
- Jangan simpan password, token, atau data pribadi pemain di repo ini.
- Gambar (logo, piala, foto juara) tertanam langsung di `index.html`.
