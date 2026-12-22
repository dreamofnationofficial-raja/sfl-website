# Serah-terima: melanjutkan kerja sfl-website (untuk AI/developer baru)

Baca file ini dulu, lalu `CLAUDE.md` (aturan kerja). Status per 8 Des 2026.

## 1. Gambaran singkat
- Website resmi **SFL (Student Football League)**: liga sepak bola antar-SD (U-8, U-10, U-12), **Jabodeta** (Bekasi tidak ikut). Domain **sfliga.com**.
- Hosting **Netlify**, auto-deploy dari branch `main` repo `dreamofnationofficial-raja/sfl-website` (~1 menit). Tidak ada build step: HTML/CSS/JS statis.
  - Repo GitHub **publik** (sejak 13 Des 2026). Saat repo privat, Netlify paket gratis memblokir commit dari Claude ("unrecognized Git contributor"), jadi update tidak tayang. Jangan jadikan privat lagi tanpa upgrade Netlify.
  - Situs Netlify: `coruscating-gumdrop-aa7f01` (site id `b3cc8df8-763d-459e-9121-a59d8f20d025`). Setelah push, cek status deploy lewat konektor Netlify, lalu cek sfliga.com (host diizinkan di environment "SFL website").
- Database & login: **Supabase** (project `sfl-portal`). Kunci di `portal/config.js` adalah *publishable key* (aman publik). Kunci `service_role` TIDAK ada di repo dan tidak boleh ditaruh di repo.
- Pemilik bukan programmer: jelaskan hasil, bukan langkah teknis. Bahasa Indonesia santai-profesional.

## 2. Peta file
| Bagian | File |
|---|---|
| Halaman utama | `index.html` (satu file, gambar base64 tertanam → edit pakai skrip/replace kecil, jangan tulis ulang utuh). Isi diatur di blok `CONFIG` dan `SFL` ("EDIT DI SINI"). |
| Header/hero | Maskot Seagel & Tuzuu `img/maskot/*.webp` (pose berganti, diketuk = lompat + konfeti, JS `celebrate()`), tombol `.orbit` + `place()`. Bingkai SVG pita biru→lime + lapangan; Grand Champions pakai lencana bintang `.gcmark` (piala perisai di poster = piala Regional, jangan dipakai untuk GC). |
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
- Bagian "Sekolah yang pernah bertanding di SFL" (19 sekolah: Season 2 + 6 sekolah Season 1; logo Season 1 dipotong dari poster drawing, resolusi rendah, ganti jika ada file asli).
- Config: IG `@sfl.junior`, biaya Rp1.500.000 per tim per kategori (2 tim = 2×, dikonfirmasi), 14–15 pemain per tim, batas lahir (poster, dikonfirmasi 13 Des 2026) U-8 2019–2020, U-10 2017–2018, U-12 2015–2016 (`lahirMin`–`lahirMax`). Maskot: Seagel = tetesan air, Tuzuu = monster hijau (dikonfirmasi).
- Header maskot (13 Des 2026): Seagel & Tuzuu menggantikan medali, animasi pose + konfeti saat diketuk; 4 tombol kompetisi (di HP 2×2).
- Gaya sosmed SFL Junior: biru, lime, gradasi pink-peach, font Bagel Fat One + Archivo Black. Emas khusus Grand Champions.
- "Perjalanan satu musim": Parent Cup → GCS → Regional Series → Grand Champions (paling menonjol). Bagan hanya Regional Series & Grand Champions; GCS bukan jalur ke Grand Champions.
- Info poster Regional Series Jakarta: 31 Jan 2027, lokasi masih dicari (bukan ACS East Campus lagi), 7v7, 10 tim/kategori, grup 2×10, semifinal & final 2×12 (final dikonfirmasi pemilik).

## 5. Masih ditahan (tunggu keputusan pemilik)
1. **ID card + QR (disetujui idenya, DITAHAN sampai pemilik meeting dengan para penanggung jawab SFL)**. Rencana:
   - Setiap ID card diberi QR berisi token acak (bukan `kode_id` berurutan). Panitia scan pakai kamera HP di halaman admin (wajib login panitia; orang luar hanya melihat "Khusus panitia"). Layar menampilkan foto dari database + status VALID/TIDAK VALID; kehadiran tercatat, scan ganda diberi peringatan. Cadangan: ketik nomor ID manual.
   - Peserta per tim **fleksibel**: pemain, pelatih, asisten pelatih (opsional). ID card hanya dicetak untuk orang yang datanya diisi & disetujui (asisten pelatih kosong → tidak dicetak; berlaku sama untuk peran lain).
   - Butuh perubahan skema (tabel official per tim + token QR + check-in) → pemilik menjalankan SQL di Supabase.
   - Menurut pemilik, dengan QR ini **DSP tidak perlu dibuat rumit**. Keputusan final format DSP menunggu fitur QR.
2. Admin uji modul Pertandingan pakai kompetisi percobaan, lalu dihapus.
3. **Sebelum pendaftaran dibuka**: jalankan `supabase/hapus-data-percobaan.sql` (langkah 2 masih dikomentari) + kosongkan file di bucket `dokumen` dan `logo` lewat UI Supabase.
4. Format grup final (8/12/16 tim).
5. Regulasi resmi SFL 2027.
6. Uji formulir daftar tunggu (isi "SD Tes…", cek menu Tunggu).
7. Logo: file asli SD Al Jannah, logo SD Islam Ruhama tanpa kotak hijau, konfirmasi nama "Al Wildan 4 Jakarta".
8. Nomor WA panitia & rekening → isi `waPanitia` dan `rekening` di `portal/config.js`.

Konten Instagram: diparkir, jangan diangkat kecuali pemilik minta.

## Rekam jejak (galeri per season)
- Di bagian "Rekam jejak", tiap season bisa diklik dan menampilkan foto momennya (panah, thumbnail, layar penuh). Data foto ada di `SFL.archive[].photos` di `index.html`.
- Foto Season 1 (30 Agustus 2025, Jonas Mini Soccer) diambil dari folder Drive "Foto" milik panitia, disimpan di `img/arsip/s1/` (`NN.webp` besar, `NN-k.webp` thumbnail).
- Tombol "SFL 2027" bercabang ke Regional Series & Grand Champions. Fotonya masih kosong (tampil maskot + "foto menyusul"), isi `photos` di `kids` setelah event.
- Semua judul/headline memakai Bagel Fat One; label kecil tetap Archivo Black.

## Bagian terinspirasi Gothia Cup (13 Des 2026)
- **SFL dalam angka** (`SFL.stats`): 54 tim, 114 pertandingan (S1 3×15 + S2 3×23, tanpa perebutan juara 3), 756 pemain (54 × rata-rata 14, angka pemilik), jumlah sekolah otomatis dari `SFL.peserta`, 2 season. Angka menghitung naik saat terlihat.
- **Pengumuman** (`SFL.news`, 3 teratas tampil), **Kenapa ikut SFL** (`SFL.why`, foto dari arsip), **Untuk orang tua & sekolah** (`#info`: 4 langkah + fakta; kelas CSS `.flow` karena `.steps` dipakai formulir).
- Menunggu bahan: video highlight, logo partner/sponsor, testimoni, info tim medis.
- Foto Season 2 dari Drive panitia → `img/arsip/s2/` (4 foto + foto juara tertanam). Logo partner Season 1 & 2 (dipotong dari gambar sponsor, latar dibuat transparan) → `img/partner/`, data `SFL.partners`, tampil di bagian Partner ("Sudah bersama SFL").

## Upgrade profesional (13 Des 2026)
- **Preview link** (WA/IG/Facebook): `img/og-sfl.jpg` 1200×630 (maskot + SFL 2027), meta `og:image` & `twitter:card` di `index.html`. WhatsApp menyimpan cache preview; link yang pernah dibagikan bisa butuh waktu untuk berganti.
- **Kebijakan Privasi** di `/kebijakan-privasi/` (draf berdasarkan data yang benar-benar dikumpulkan portal; perlu ditinjau penanggung jawab SFL). Ditautkan dari footer, formulir daftar tunggu, dan persetujuan di portal.
- **Foto juara Season 2** tidak lagi base64 di `index.html` → `img/arsip/s2/00.webp`. Ukuran `index.html` turun dari ±660 KB ke ±125 KB.

## Prioritas menengah (13 Des 2026)
- **Video highlight Season 2**: bagian `#highlight` (setelah "Kenapa ikut SFL"). File `video/highlight-season2.mp4` (960px, ±8 MB, faststart) + sampul `video/highlight-season2.webp`. `preload="none"`: video baru diunduh saat tombol putar diklik.
- **Halaman 404** (`404.html`): maskot + "Bolanya keluar lapangan!", tombol ke beranda & portal. Netlify otomatis memakainya.
- **Warna portal & admin** (`portal/portal.css`) disamakan dengan website: header biru SFL #0b2547, aksen lime #d4ff1a (hanya di atas warna gelap atau sebagai latar tombol), latar form tetap terang agar mudah dibaca. ID card cetak belum diubah (fitur QR masih ditahan).
- Belum: Syarat & Ketentuan (menunggu aturan refund/pembatalan dari pemilik), statistik pengunjung (perlu akun dari pemilik).

## Panel Admin jadi satu (13 Des 2026)
- Permintaan pemilik: admin cukup **satu panel**, isinya tiga menu. sfliga.com/admin sekarang: satu login, satu header, tab **Pendaftaran · Pertandingan · Daftar Tunggu** (berganti tanpa pindah halaman, isi tab tidak hilang saat pindah tab).
- Teknis: `admin/index.html` = bingkai (login + cek `is_admin` + tab, array `MENU`). Modul lama dipindah/ditetapkan di `admin/pendaftaran/`, `admin/pertandingan/`, `admin/waiting/`, dimuat lewat iframe; di dalam panel header modul disembunyikan (`.embed .top`). Alamat lama (mis. /admin/pertandingan/) otomatis diarahkan ke /admin/#pertandingan.
- Pemilik akan mengirim permintaan lanjutan untuk panel ini.

## Pengujian menyeluruh panel admin (13 Des 2026)
- Pemilik menyimpan **secret key Supabase** di Network secrets environment sesi Claude ("Supabase SFL secret key (pengujian)", header `apikey`) dan memilih membiarkannya. Proxy menyisipkannya ke SEMUA permintaan ke `kedbogobcdmlnovffxhi.supabase.co` → semua permintaan dari sesi berjalan sebagai service_role (login pengguna diabaikan), dan Supabase menolak kunci itu dari browser.
- Cara uji: skrip Python (REST/Auth admin) + Playwright yang meneruskan permintaan Supabase lewat Node (bukan browser) dan menjawab `rpc/is_admin` = true. Pengaman tim & pemain sekarang mengenali service_role (`supabase/patch-kunci-induk.sql`, sudah dijalankan pemilik; juga di schema.sql).
- Data uji selalu bernama "SD TES …", venue "TES …", akun `claude-tes-*@sfliga.com`; dihapus setelah uji (termasuk file di bucket dokumen). `supabase/hapus-data-percobaan.sql` juga menghapus akun `claude-tes-*`.
- Diuji & lulus: daftar tunggu (website → admin, status & catatan), pendaftaran (setujui/tolak/setujui ulang pemain, peringatan umur, setujui tim, tandai lunas, nomor ID otomatis, cetak ID card), pertandingan (buat kompetisi, pilih tim, undi grup, 15 laga otomatis, gol biasa/penalti/bunuh diri/nomor tak terdaftar, status, klasemen + head-to-head, isi bagan, Gladiator gol & penalti sudden death, pemenang maju otomatis, top skor, DSP, hapus kompetisi), website publik (bagan/klasemen/jadwal/top skor, nama disingkat, centang tampil/sembunyi), desktop & HP.
- Diperbaiki dari hasil uji: pesan error tertutup kotak dialog; tombol Selesai memakai data lama (Gladiator/gol baru); perkiraan jam tidak muncul setelah "Pilih semua"/"Undi"; ID card urut nomor punggung; kalimat batas umur.
- Panduan pemakaian untuk pemilik: `docs/PANDUAN-ADMIN.md`.

## ID card QR, registrasi venue & data pemain tersimpan (14 Des 2026)
- **Skema:** `supabase/patch-qr-registrasi.sql` (juga digabung ke `schema.sql`). Menambah `players.qr_token` & `asal_player_id`, tabel `officials` (pelatih maks 1, asisten maks 2: atur di `portal/config.js` → `officials`), tabel `checkins`, RPC `sfl_scan(p_kode, p_catat, p_season)` khusus admin. **Pemilik harus menjalankan patch ini di Supabase → SQL Editor sebelum fitur dipakai.** Sudah diuji di Postgres lokal: aman dijalankan berulang di atas database lama yang berisi data.
- **Portal:** tombol "Ambil dari data sebelumnya" (pemain & official). Pemain yang umurnya tidak cocok kategori otomatis tidak bisa dipilih; nomor punggung yang bentrok dikosongkan. Bagian "3. Official tim (opsional)". Dashboard hanya menampilkan tim musim `CFG.season`.
- **Admin Pendaftaran:** verifikasi official, setujui tim ikut menyetujui official; kartu official warna lime; semua kartu ber-QR. Daftar hanya musim berjalan.
- **Tab Registrasi** + halaman **/cek/**. Validitas: orang disetujui + tim disetujui + lunas + kartu musim berjalan. Check-in sekali per orang per hari (tanggal WIB).
- **Kebijakan privasi** diubah: data pemain disimpan lintas musim, bisa diminta dihapus, dihapus bila sekolah absen 2 musim berturut-turut (usulan, minta konfirmasi pemilik).
- Uji: Postgres + PostgREST lokal dengan skema asli, alur portal → admin → cetak → scan kamera (video palsu berisi kartu) → /cek. Bug yang ketemu & diperbaiki: `text[] || 'teks'` di `sfl_scan` (pakai `array_append`).

- **15 Des 2026:** `sfl_scan` kini menolak kartu bila tim tidak ada di `event_teams` event bertanggal hari ini (`supabase/patch-scan-event.sql`, sudah digabung ke `schema.sql`). Alasan: pemain Regional yang timnya tidak lolos tidak boleh masuk Grand Champions. Tab Registrasi menampilkan event hari ini dan hanya menghitung kehadiran tim yang bertanding.
- **Ganti QR** (admin Pendaftaran, pemain/official disetujui): set `qr_token` acak baru dari browser admin; QR lama tidak ditemukan lagi oleh `sfl_scan`. `kode_id` tetap.
- **Skuad khusus per kompetisi** (`event_squad`, `supabase/patch-skuad.sql`): diatur admin di Pertandingan → Tim & format → 4. Skuad khusus. `sfl_scan` menolak orang di luar skuad bila tim punya skuad di event hari itu. Registrasi hanya menghitung anggota skuad.

## Panel LO (16 Des 2026)
- **Skema** `supabase/patch-lo.sql` (digabung ke `schema.sql`): tabel `lo_akses` (token, PIN 6 angka, peran lapangan/registrasi, tanggal, lapangan, aktif, kunci 10× PIN salah), `kartu` (kuning/merah per laga), `lo_foto` (tautan foto bertanda tangan untuk layar scan LO), kolom `lo_id` di `goals` & `checkins`. `sfl_scan` dipecah jadi `sfl_scan_inti` (internal) + pembungkus admin. RPC publik `lo_data`, `lo_aksi`, `lo_scan` cek token+PIN; mengisi hanya pada `tanggal` akses (WIB).
- **Admin → tab "Petugas LO"** (`admin/lo/`): buat otomatis per lapangan dari jadwal, kirim WA (wa.me/?text=), ganti PIN, nonaktifkan, siapkan foto.
- **Panel LO** (`lo/index.html`): PIN disimpan di HP (localStorage per token). Lapangan: laga berjalan/berikutnya, + gol, kartu, Gladiator, selesai, buka lagi; muat ulang otomatis 15 detik. Registrasi: kamera/ketik kode.
- **Pertandingan:** kartu tampil & bisa ditambah/hapus admin di halaman laga; pengaturan "Nomor lapangan pertama" (`pengaturan.lapMulai`) agar beberapa kategori di venue yang sama tidak bentrok lapangan.
- Menu tab admin di HP memakai nama pendek (Daftar, Scan, Laga, Tunggu, LO); juga diperbaiki `.tabs` admin yang tertimpa `.tabs` portal.css (lebar menu menyempit di HP).

## Akun Tim & Pemain (15 Des 2026)
- Portal sekolah berganti nama **Akun Tim SFL**. Beranda: tombol "Masuk" + "Daftar akun" (→ `/portal/#daftar`, langsung tab Buat akun).
- Menu **Pemain** (`/portal/#pemain`): simpan pemain & pelatih/official kapan saja (tanpa tim), lengkap dengan foto/akta/rapor. Data milik akun, berlaku seterusnya.
- Halaman tim: "Ambil dari Pemain" (pemain di luar batas umur tidak bisa dipilih). Pemain/official baru di tim otomatis tersimpan ke Pemain; mengubah data di tim ikut memperbarui Pemain.
- Admin: Pendaftaran → **Semua akun tim** (daftar akun, jumlah tersimpan, riwayat ikut) → detail berisi pemain & official dengan dokumen.
- Database: `supabase/patch-pemain-saya.sql` (tabel `anggota` + kolom `anggota_id`, isi awal dari data pemain lama). Tidak mengubah status pemain.

## Kalender event & status pendaftaran (15 Des 2026)
- Akun tim: bagian **Kalender event SFL 2027** (Regional Jakarta/Bogor/Depok/Tangerang, GCS, Parent Cup, Grand Champions). Tiap event: tanggal, venue, batas daftar, biaya, sisa kuota per kategori, tombol "Ikut U-x". Satu sekolah boleh ikut beberapa event; satu tim per kategori per event.
- **Tim saya**: garis 5 langkah (Lengkap → Diajukan → Disetujui → Lunas → Siap main) + kalimat "langkah berikutnya" (apa yang masih kurang).
- Admin: Pendaftaran → **Kalender event**: tambah/ubah event, status (Segera dibuka / Pendaftaran dibuka / Ditutup / Khusus tim lolos / Selesai), kuota, jumlah terdaftar per kategori. Event yang sudah punya tim tidak bisa dihapus. Daftar tim punya kolom & filter Event.
- Kuota dihitung dari tim yang sudah diajukan/disetujui (draft tidak). Dicek saat "Ikut" dan saat mengajukan verifikasi.
- Semua event awal berstatus "Segera dibuka" (Grand Champions = undangan). Admin yang membuka pendaftaran.
- Tab Pertandingan: calon tim diambil dari kompetisi yang sama (Grand Champions mengambil dari Regional Series).
- Database: `supabase/patch-kalender.sql`.

## Jadwal & hasil tim + unduh ID card (15 Des 2026)
- Akun Tim → menu **Jadwal & hasil**: laga tim (jam, lapangan), "laga berikutnya", skor live (refresh 20 dtk saat ada laga berjalan), klasemen grup, pencetak gol tim, semua laga kategori. Data dari RPC `tim_laga` (patch `supabase/patch-jadwal-tim.sql`); nama pemain tim lain disingkat.
- Desain ID card baru `portal/idcard.js`: depan (foto, nama, sekolah, kategori, event, no punggung, peran; pemain biru, official lime), belakang (QR + kode, aturan, maskot). A4 3×3, halaman belakang dicerminkan untuk cetak bolak-balik "balik di sisi panjang", skala 100%. Kertas tebal/art carton + laminasi.
- Sekolah bisa unduh/cetak ID card sendiri di halaman tim (bagian 7) setelah tim disetujui. Admin cetak dengan desain yang sama.

## ID card: desain modern-ceria + latar foto otomatis (15 Des 2026)
- Desain lanskap ala KTP (tanpa lubang lanyard): latar gelap lampu stadion, logo SFL Junior, foto besar berbingkai lime, panel logo sekolah + nama + nomor punggung, maskot mengintip; belakang = Tuzuu & Seagel memegang papan QR. Panitia tidak mencetak; sekolah unduh/cetak dari Akun Tim.
- Saat sekolah menekan "Unduh / cetak ID card", latar foto anak otomatis diganti latar template kartu (MediaPipe `selfie_multiclass_256x256`, dimuat dari jsDelivr + storage.googleapis.com, diproses di perangkat; foto tidak dikirim ke mana pun, foto asli di database tidak berubah). Bila gagal (HP lama/offline), foto asli dipakai.

## Pengumuman di Akun Tim (15 Des 2026)
- Tabel `pengumuman` (patch `supabase/patch-pengumuman.sql`). Sasaran: semua akun / peserta event (`agenda_id`) / kategori. RLS: sekolah hanya membaca yang tampil & ditujukan kepadanya; tulis hanya admin.
- Admin: tab ke-6 **Pengumuman** (`admin/pengumuman/`), termasuk hitungan "terlihat oleh N akun" dan tombol salin untuk WhatsApp.
- Portal: menu **Pengumuman** (`#info`) dengan lencana jumlah belum dibaca (disimpan di perangkat), kartu pengumuman disematkan/baru di beranda akun.

## Daftar tunggu dihapus (15 Des 2026)
- Formulir daftar tunggu di beranda diganti ajakan **Buat akun tim** (`#daftar` → `/portal/#daftar`). Tab Daftar Tunggu dihapus dari Panel Admin (`admin/waiting/` dihapus). 2 data uji di `waiting_list` dihapus; tabelnya dibiarkan (tidak dipakai).

## Regulasi Regional Series 2027 (dari pemilik, 19 Des 2026)
- Venue Regional Jakarta 31 Jan 2027: **ACS Jakarta (East Campus)**, Jl. ACS Jkt, RT.7/RW.2, Setu, Cipayung, Jakarta Timur 13880 (diisi di agenda + kompetisi Jakarta U-8).
- 7 vs 7, 10 tim per kategori (U-8/U-10/U-12), format grup; penyisihan 2×10, semifinal & final 2×12.
- Kuota **14 pemain + 1 pelatih** (`CFG.maxPemain` 14; `minPemain` 7, dikonfirmasi pemilik). Asisten pelatih (maks 2, opsional) tetap boleh — dikonfirmasi pemilik.
- **Juara 3 bersama** (tanpa perebutan tempat ketiga). 15 medali per tim untuk juara 1, 2, dan 3 bersama.
- **Hanya juara 1** tiap kategori per Regional lolos ke Grand Champions → GC 4 tim per kategori (kuota agenda GC = 4). Contoh bagan GC: semifinal → final.
- Halaman FAQ lengkap: `/faq/`.

## Statistik pengunjung (20 Des 2026)
- `stat.js` (GoatCounter, tanpa cookie) dipasang di beranda, FAQ, Kebijakan Privasi, 404, dan halaman Akun Tim. TIDAK di admin/LO/cek.
- Aktif setelah `KODE` di `stat.js` diisi kode akun GoatCounter pemilik (mis. "sfliga"). Event klik: klik-daftar-akun, klik-masuk-akun, klik-whatsapp, klik-instagram, klik-faq, klik-partner, putar-video-highlight.
- Kebijakan Privasi sudah menjelaskan statistik ini.

## Batas pemain per akun (20 Des 2026)
- Maks **100 pemain** tersimpan per akun (menu Pemain), keputusan pemilik. `CFG.maxPemainAkun` (UI) + `anggota_guard` di DB (`supabase/patch-batas-pemain.sql`). Admin/kunci induk tidak dibatasi. Per tim tetap 7–14.

## Data percobaan dibersihkan (21 Des 2026)
- Semua akun sekolah percobaan (5) + tim/pemain/file dihapus. Tersisa 4 akun admin, kalender 7 event, kompetisi Regional Jakarta U-8 (kosong).
- Email resmi noreply@sfliga.com aktif (Resend, domain terverifikasi; Supabase Confirm email ON; template docs/email/).

- **Notifikasi email otomatis** (22 Des 2026): trigger `teams_notif` + RPC `kirim_pengumuman_email`, log di tabel `notif_log`, kunci Resend di Supabase Vault `resend_api_key`. Panduan: `docs/SETUP-EMAIL.md`.
