# Panduan Panel Admin SFL

Untuk panitia SFL. Semua dikerjakan di **sfliga.com/admin**, bisa dari laptop atau HP. Login sekali, lalu pilih salah satu tab di bagian atas.

Alur satu musim: **Daftar Tunggu** (sekolah tertarik) → **Pendaftaran** (sekolah daftar resmi, diverifikasi, bayar, cetak ID card) → **Registrasi** (scan ID card di pintu masuk venue) → **Pertandingan** (hari H).

Semua langkah di panduan ini sudah diuji dari awal sampai akhir dengan data percobaan (13 Desember 2026).

---

## 1. Tab Daftar Tunggu

Berisi sekolah yang mengisi formulir **"Amankan tempat sekolahmu"** di halaman utama sfliga.com, sebelum pendaftaran resmi dibuka.

- **Cari**: ketik nama sekolah, pelatih, atau nomor WA.
- **Filter** menurut kota dan status.
- **Status tiap sekolah**: Baru → Sudah dihubungi → Sudah daftar di portal (atau Tidak jadi). Pilih dari kotak di baris sekolah, dan perubahan langsung tersimpan.
- **Catatan internal**: tulis di kotak catatan (misalnya "sudah ditelepon, tunggu rapat komite"). Tersimpan otomatis begitu pindah dari kotak, dan sekolah tidak bisa melihatnya.
- **Export CSV**: unduh semua data untuk dibuka di Excel / Google Sheets.

---

## 2. Tab Pendaftaran

Sekolah mendaftar lewat **sfliga.com/portal**: membuat akun, mengisi tim per kategori, pemain (nomor punggung, foto, akta, rapor), surat sekolah, lalu mengunggah bukti bayar. Panitia memeriksanya di tab ini.

### Halaman daftar tim
- Angka di atas: jumlah sekolah, tim, yang menunggu verifikasi, bukti bayar yang perlu dicek, dan tim yang **siap main** (disetujui + lunas).
- Filter kota / kategori / status / pembayaran, lalu cari nama sekolah.
- Tanda **⚠ umur** di kolom Pemain berarti ada pemain di luar batas lahir kategori itu.
- Klik **Periksa** untuk membuka satu tim.

### Memeriksa satu tim
1. Cek data penanggung jawab dan head coach (nomor WA bisa langsung diklik).
2. Cek dokumen: surat sekolah, bukti bayar, lalu foto / akta / rapor tiap pemain. Klik gambar untuk memperbesar.
3. Per pemain:
   - **Setujui**.
   - **Tolak**: wajib tulis alasan, dan alasan ini dilihat sekolah.
   - **Batalkan** / **Setujui ulang** kalau salah klik.
4. **Official tim** (pelatih, asisten pelatih) ada di bawah daftar pemain. Sifatnya opsional: kalau sekolah tidak mengisi, tidak ada yang perlu dicetak. Setujui / tolak sama seperti pemain.
5. **Setujui tim**: semua pemain dan official yang masih "menunggu" ikut disetujui. Kalau ada pemain di luar batas umur, muncul peringatan dulu.
6. **Minta perbaikan**: tulis apa yang harus diperbaiki. Data tim terbuka lagi untuk sekolah. Kabari sekolah lewat WA.
7. **Pembayaran**: setelah cek bukti transfer, klik **Tandai lunas**. Bisa juga **Tolak bukti** kalau tidak sesuai.
8. Saat pemain disetujui, **nomor ID card terbuat otomatis**, contoh `SFL27-U12-0007` (official: `SFL27-OF-0003`).

Pemain yang **diambil dari musim lalu** muncul seperti pemain biasa dengan status "menunggu". Tetap periksa ulang foto dan rapor, karena bisa saja sudah tidak terbaru.

### Cetak ID card
- **Cetak ID card tim ini** (di halaman tim) atau **Cetak ID card (filter ini)** (di daftar, untuk banyak tim sekaligus).
- Ukuran kartu ATM, urut per sekolah: official dulu (kartu **hijau lime**), lalu pemain menurut nomor punggung (kartu **biru**).
- Isi kartu: foto, nama, sekolah, kategori, nomor ID, tanggal lahir/nomor punggung (pemain) atau peran (official), dan **QR code** di pojok kanan bawah.
- Hanya pemain/official yang sudah **disetujui** yang dicetak. Cetak di kertas tebal, sebaiknya dilaminasi.
- QR hanya berisi kode acak. Kalau orang luar memindainya, yang muncul cuma tulisan "Khusus panitia SFL".
- **Kartu hilang atau ketahuan difotokopi:** buka tim → di pemain/official itu klik **Ganti QR** → konfirmasi → cetak kartu baru. QR lama dan semua fotokopinya langsung ditolak saat discan ("TIDAK DIKENAL"). Nomor ID tidak berubah.

### Export CSV pemain
Mengunduh data pemain sesuai filter, untuk arsip atau kebutuhan panitia.

---

## 3. Tab Registrasi (meja registrasi di venue)
Dipakai di pintu masuk venue. Semua pemain dan official wajib scan ID card di sini sebelum masuk.
0. **Wajib sebelum hari H:** di tab **Pertandingan**, kompetisi hari itu sudah punya **tanggal** dan **tim peserta**. Kartu hanya VALID untuk tim yang bertanding di event hari itu. Bagian atas tab Registrasi menampilkan event hari ini; kalau muncul kotak merah "Belum ada kompetisi bertanggal hari ini", semua kartu akan ditolak.
1. Buka tab **Registrasi** di HP panitia, tekan **Mulai scan**, izinkan kamera.
2. Arahkan kamera ke QR di ID card. Hasil langsung muncul dengan warna besar:
   - **Hijau, VALID**: boleh masuk. Kehadiran tercatat otomatis beserta jamnya.
   - **Oranye, SUDAH MASUK**: kartu ini sudah dipakai masuk hari ini (jamnya ditampilkan). Pastikan orangnya sama.
   - **Merah, TIDAK VALID**: jangan izinkan masuk. Alasannya tertulis, misalnya belum diverifikasi, tim belum lunas, kartu musim lalu, atau **timnya tidak bertanding di event hari ini** (contoh: tim yang tidak lolos ke Grand Champions).
   - **Merah, TIDAK DIKENAL**: QR bukan dari SFL.
3. **Cocokkan wajah orangnya dengan foto di layar HP**, bukan foto di kartu. Foto di layar diambil langsung dari database, jadi tidak bisa dipalsukan.
4. Kamera bermasalah atau QR rusak? Ketik **No. ID** di kolom bawah kamera (contoh `SFL27-U10-0007`), lalu **Cek**.
5. **Kehadiran hari ini** menunjukkan per sekolah berapa yang sudah registrasi (misalnya 12/15). Klik nama sekolah untuk melihat siapa yang belum datang.

Kalau ada panitia yang memindai QR pakai kamera HP biasa (bukan dari tab Registrasi), halaman cek tetap terbuka asalkan HP itu sudah login ke panel admin. Di sana ada tombol **Catat masuk sekarang**.

---

## 4. Tab Pertandingan

Satu **kompetisi** = satu kota + satu kategori. Contoh: Regional Series Jakarta U-10.

### A. Membuat kompetisi
1. Klik **+ Buat kompetisi**.
2. Pilih kompetisi, kota, dan kategori. Isi venue, lama kompetisi (1 atau 2 hari), dan tanggal.
3. Klik **Buat**. Kalau kompetisi dengan kota & kategori yang sama sudah ada, muncul pesan merah di kotak itu.

### B. Tim & format (tab "Tim & format")
1. **Pilih semua yang siap main**: otomatis mencentang tim yang disetujui + lunas.
2. Format: **Pakai format saran**, atau pilih sendiri jumlah grup dan babak gugur. Contoh 8 tim: 2 grup isi 4, lalu semifinal & final, total 15 laga.
3. **Undi grup otomatis**. Hasil undian masih bisa diubah manual per tim.
4. Atur jam mulai, menit per laga, dan jumlah lapangan. Di bawahnya muncul **perkiraan jam selesai** tiap hari.
5. Centang **Tampilkan … di sfliga.com** kalau hasilnya boleh dilihat publik. Bisa dimatikan kapan saja dan langsung hilang dari website.
6. Klik **Simpan & buat jadwal**. Semua laga, jam, dan lapangan terbuat otomatis.

### C. Mengisi skor di hari H (tab "Jadwal & skor", atau oleh LO lewat panel LO)
1. Klik laga.
2. Tekan **Berlangsung** saat kick-off. Di website, laga itu ditandai LIVE.
3. Setiap gol, tekan **+ Gol [nama tim]**, lalu ketik atau ketuk **nomor punggung** pencetak. Nama pemain muncul untuk dicek. Menit boleh diisi, boleh juga dikosongkan.
   - **Penalti**: pilih jenis "Penalti", dan golnya tetap masuk top skor.
   - **Bunuh diri lawan**: pilih jenis itu, lalu ketik nomor pemain lawan. Gol masuk ke tim yang diuntungkan, tapi tidak masuk top skor.
   - Nomor yang tidak terdaftar tetap dicatat sebagai gol tim, tanpa nama.
   - Salah input? Tekan **×** di gol itu.
4. Skor terhitung otomatis dari daftar gol.
5. Tekan **Selesai** saat peluit akhir.

### D. Gladiator (babak gugur yang imbang)
- Laga gugur yang imbang **tidak bisa** ditandai selesai sebelum hasil Gladiator dicatat. Aplikasi akan mengingatkan.
- Di kotak GLADIATOR:
  1. Pilih pemenang.
  2. Pilih cara: **Gol Gladiator** (isi waktu, misalnya `1:42`, dan fase 3v3/2v2/1v1 terisi otomatis dari waktunya; nomor pencetak boleh diisi) atau **Penalti sudden death** (isi skor penalti, tidak boleh imbang dan harus sesuai pemenang).
  3. Tekan **Simpan hasil Gladiator**, lalu **Selesai**.
- Gol Gladiator tidak masuk skor waktu normal maupun top skor.

### E. Klasemen & bagan
- **Klasemen** terhitung otomatis dengan urutan: poin (menang 3, seri 1) → head-to-head → selisih gol → jumlah gol → Gladiator. Kolom "Ket." menunjukkan penentu yang dipakai.
- Setelah semua laga grup selesai, tekan **Isi bagan dari klasemen**. Semifinal langsung terisi.
- Pemenang tiap laga gugur **otomatis maju** ke laga berikutnya saat ditandai Selesai.
- Tab **Bagan** dan **Top skor** bisa dilihat kapan saja.

### Skuad khusus (opsional, mis. Grand Champions)
Di tab **Tim & format**, bagian **4. Skuad khusus**, klik **Atur skuad** pada tim, centang pemain & official yang dibawa, lalu **Simpan skuad**.
- Saat registrasi, hanya yang ada di skuad yang **VALID**. Yang lain ditolak: "Tidak terdaftar di skuad tim untuk event hari ini".
- Tim yang skuadnya tidak diatur: semua pemain & official yang disetujui boleh masuk (cocok untuk Regional).
- **Hapus skuad** mengembalikan tim ke aturan "semua boleh".

### F. Cetak DSP
- **Cetak DSP** di halaman laga (satu laga) atau di jadwal (satu hari penuh).
- Satu lembar per tim per laga: nomor punggung, nama, nomor ID, kolom main/cadangan/kapten/gol/kartu, dan tanda tangan pelatih, wasit, serta pengawas.

### G. Menghapus kompetisi
Tab **Tim & format** → **Hapus kompetisi**. Ada dua konfirmasi, termasuk mengetik `HAPUS`. Jadwal, skor, dan gol ikut terhapus, tapi data sekolah dan pemain tidak.

---

## 4b. Tab Petugas LO (link + PIN untuk petugas lapangan & registrasi)

Petugas lepas (LO) **tidak perlu akun**. Mereka cukup menerima **link + PIN** lewat WhatsApp, lalu membuka panel khusus di HP-nya (sfliga.com/lo). LO tidak bisa membuka data pendaftaran, dokumen anak, atau mengubah kompetisi.

- **LO Lapangan**: hanya melihat laga di lapangannya pada tanggal tugasnya. Bisa: mulai laga, catat gol (nomor punggung), kartu kuning/merah, hasil Gladiator, dan "Laga selesai". Setelah laga selesai, layar langsung menawarkan laga berikutnya.
- **LO Registrasi**: hanya scan ID card (kamera HP atau ketik nomor ID). Hasilnya sama seperti tab Registrasi: hijau VALID, kuning SUDAH MASUK, merah TIDAK VALID, lengkap dengan foto untuk dicocokkan.
- Semua isian LO **langsung masuk** ke panel admin (tab Pertandingan & Registrasi) dan sfliga.com. Gol/kartu/scan dari LO diberi tanda "dicatat LO".

### Langkah menjelang hari H
1. Pastikan jadwal sudah dibuat di tab **Pertandingan** dan setiap laga punya **nomor lapangan**. Bila U-8, U-10, U-12 main di venue & hari yang sama, isi **Nomor lapangan pertama** di Tim & format (mis. U-8 mulai 1, U-10 mulai 2, U-12 mulai 3) supaya lapangannya tidak bentrok.
2. Buka tab **Petugas LO**, pilih tanggalnya, lalu tekan **Buat otomatis** → satu akses per lapangan + satu LO Registrasi. Tambah akses lain dengan **+ Tambah akses** (mis. 2 LO registrasi).
3. Tekan **Ubah** untuk mengganti nama sesuai petugasnya, lalu **Kirim via WhatsApp** (atau **Salin pesan**). Pesannya sudah berisi link, PIN, tugas, dan tanggal.
4. Anda sendiri bisa membuka panel LO lewat **Buka panel** (masukkan PIN yang tertera).

### Penting
- Akses **hanya bisa mengisi pada tanggal tugasnya**. Di hari lain LO hanya bisa melihat jadwal.
- PIN salah 10 kali → akses terkunci. Tekan **Ganti PIN** (atau Nonaktifkan lalu Aktifkan) dan kirim ulang.
- Petugas berhenti / HP hilang → **Nonaktifkan** atau **Hapus**. Link lama langsung tidak berlaku. Data yang sudah dicatat tetap aman.
- **Foto untuk layar scan LO** disiapkan otomatis setiap kali tab Petugas LO dibuka (khusus orang di tim yang bermain tanggal itu, berlaku sampai sehari setelahnya). Setelah menyetujui pemain baru, buka tab ini lagi.
- Setelah event selesai, nonaktifkan semua akses tanggal itu.

---

## 5. Yang tampil di sfliga.com

Bagian **"Jalan menuju Grand Champions"** → Regional Series → pilih kota & kategori:
- **Bagan**, **Klasemen**, **Jadwal & hasil** (dengan pencetak gol), **Top skor**.
- Nama pemain **disingkat** (misalnya "Andi P."), untuk perlindungan data anak. Dokumen pemain tidak pernah tampil.
- Website memperbarui hasil sendiri sekitar setiap 45 detik.
- Hanya kompetisi yang dicentang "Tampilkan di sfliga.com" yang muncul.

---

## 6. Tips hari H
- Meja registrasi: siapkan minimal 2 HP yang sudah login, dan charger/powerbank. Untuk sekolah yang datang bersamaan, satu HP per antrean.
- Satu LO per lapangan cukup memegang HP yang membuka link panel LO-nya (tab Petugas LO).
- Isi gol langsung saat terjadi, supaya website live tetap akurat.
- Sinyal lemah? Tunggu sampai muncul pesan "Gol tercatat" / "Laga selesai" sebelum menekan tombol berikutnya.
- Kalau ada pesan merah, baca isinya. Pesan itu selalu menjelaskan apa yang kurang.

## Akun tim (data tersimpan tiap sekolah)
Tab **Pendaftaran** → tombol **Semua akun tim**. Isinya semua akun yang pernah dibuat di sfliga.com/portal, jumlah pemain & official yang mereka simpan di "Pemain saya", dan musim/kategori yang pernah diikuti. Klik **Lihat** untuk melihat pemain, pelatih, dan dokumennya. Panitia hanya melihat; perubahan dilakukan sekolah dari akunnya.

## Kalender event (membuka pendaftaran)
Tab **Pendaftaran** → **Kalender event**.
1. Klik **Ubah** pada event untuk mengisi tanggal, venue, kuota per kategori, batas pendaftaran, dan biaya.
2. Ganti status ke **Pendaftaran dibuka**. Sejak saat itu sekolah melihat tombol "Ikut U-8 / U-10 / U-12" di akunnya.
3. Kolom **Terdaftar per kategori** menunjukkan tim yang sudah diajukan/disetujui dibanding kuota (draft ditulis terpisah). Kalau kuota penuh, sekolah lain tidak bisa ikut kategori itu.
4. Setelah pendaftaran selesai, ganti status ke **Ditutup**; setelah event, **Selesai**. Grand Champions memakai status **Khusus tim lolos** (sekolah tidak mendaftar sendiri).
5. Tombol **Tim** membuka daftar tim untuk event itu.

## Cetak ID card fisik
- Desain baru: depan (foto, nama, sekolah, kategori, event, nomor punggung) dan belakang (QR untuk scan). Pemain biru, pelatih/asisten lime.
- Di jendela cetak: kertas A4, skala **100%** (jangan "fit to page"), cetak **bolak-balik, balik di sisi panjang** (long edge). Kalau printer tidak bisa bolak-balik: cetak halaman depan dulu, masukkan lagi kertasnya, lalu cetak halaman belakang.
- Satu lembar A4 = 9 kartu. Gunting mengikuti garis putus-putus, pakai kertas tebal/art carton, lalu laminasi supaya QR tetap mudah discan.
- Sekolah juga bisa mengunduh/cetak kartunya sendiri dari Akun Tim setelah tim disetujui.
