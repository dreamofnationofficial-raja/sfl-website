# Setup email resmi noreply@sfliga.com (Resend + Supabase)

Email verifikasi akun & lupa password dikirim Supabase. Pengirim bawaan Supabase hanya untuk uji coba
(kuota sangat kecil, sering masuk spam). Langkah di bawah memasang pengirim resmi atas nama SFL.

## 1. Daftar Resend & verifikasi domain
1. Daftar gratis di resend.com (paket gratis: 3.000 email/bulan, 100 email/hari).
2. Menu **Domains → Add domain** → isi `sfliga.com` (region: Tokyo / ap-northeast-1).
3. Resend menampilkan beberapa **DNS record** (MX + TXT untuk `send.sfliga.com`, TXT DKIM `resend._domainkey`).
   Tambahkan semuanya di tempat domain sfliga.com dikelola:
   - Jika domain memakai Netlify DNS: Netlify → **Domains** → sfliga.com → **Add new record**.
   - Jika di penyedia domain (Niagahoster, Rumahweb, Cloudflare, dll.): menu DNS / DNS Management.
   - Tambahkan juga TXT DMARC: nama `_dmarc`, nilai `v=DMARC1; p=none;`
4. Kembali ke Resend → **Verify DNS records**. Biasanya beberapa menit, paling lama 24 jam.
5. **API Keys → Create API key** (izin: Sending access, domain: sfliga.com). Salin kuncinya.
   Jangan kirim kunci ini lewat chat; langsung tempel di Supabase (langkah 2).

## 2. Pasang di Supabase
Supabase → project SFL:
1. **Authentication → Emails → SMTP Settings** → aktifkan *Enable custom SMTP*:
   - Sender email: `noreply@sfliga.com`
   - Sender name: `SFL - Student Football League`
   - Host: `smtp.resend.com` · Port: `465`
   - Username: `resend` · Password: API key Resend
2. **Authentication → Rate Limits** → *Rate limit for sending emails*: naikkan ke `100` per jam.
3. **Authentication → URL Configuration**:
   - Site URL: `https://sfliga.com`
   - Redirect URLs: tambahkan `https://sfliga.com/portal/` dan `https://sfliga.com/**`
4. **Authentication → Emails → Templates** (salin isi file di `docs/email/`):
   | Template Supabase | Subject | Isi (Source / HTML) |
   |---|---|---|
   | Confirm signup | Aktifkan Akun Tim SFL | `docs/email/1-konfirmasi-akun.html` |
   | Reset Password | Atur ulang password Akun Tim SFL | `docs/email/2-reset-password.html` |
   | Change Email Address | Konfirmasi email baru Akun Tim SFL | `docs/email/3-ganti-email.html` |

## 3. Uji
Buat akun percobaan di sfliga.com/portal dengan email pribadi → cek email masuk dari
`noreply@sfliga.com` (bukan spam), klik tombol → akun aktif. Uji juga "Lupa password".
Hapus akun percobaan setelahnya.

## Notifikasi email otomatis ke sekolah

Database mengirim email lewat Resend (dari noreply@sfliga.com) saat status tim berubah:
diajukan → "sedang diperiksa", disetujui → "silakan transfer", perlu perbaikan (beserta catatan),
pembayaran lunas → "siap main + ID card", bukti bayar ditolak. Pengumuman dikirim ke email hanya bila admin
menekan **✉ Kirim ke email sekolah** di tab Pengumuman. Riwayat email per tim ada di detail tim (tab Pendaftaran).

Pemasangan (sekali):
1. Supabase → SQL Editor → jalankan `supabase/patch-notif-email.sql`.
2. Resend → API Keys → Create API Key (nama `sfl-notif`, Sending access, domain sfliga.com) → salin.
3. Supabase → Project Settings → **Vault** (atau Integrations → Vault) → Add new secret:
   name `resend_api_key`, value = kunci tadi. Kunci tidak pernah ditulis di repo.
4. Tab Pengumuman menampilkan "✉ Email otomatis aktif".

Batas paket gratis Resend: 100 email/hari, 3.000/bulan. Email tanpa kunci hanya dicatat (status "Belum aktif").
