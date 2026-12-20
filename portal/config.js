/* =====================================================================
   PENGATURAN PORTAL SFL — ubah di sini, portal & admin otomatis mengikuti.
   ===================================================================== */
window.SFL_PORTAL = {
  // Dari Supabase → Project Settings → API. "anon public key" aman ditaruh di sini.
  // JANGAN PERNAH menaruh "service_role key" di file ini.
  supabaseUrl: "https://kedbogobcdmlnovffxhi.supabase.co",
  supabaseAnonKey: "sb_publishable_Ec-_IoAdGQuc4M0nq3erxA_L2opEfuh",

  season: 2027,
  // Desain ID card: "lanskap" (mendatar seperti KTP) atau "potret" (tegak). Kartu berlaku satu musim.
  idcardDesain: "lanskap",
  kompetisi: "Regional Series",
  kota: ["Jakarta", "Bogor", "Depok", "Tangerang"],

  // Batas umur (sesuai poster SFL 2027): pemain harus lahir di antara lahirMin dan lahirMax.
  kategori: {
    "U-8":  { lahirMin: "2019-01-01", lahirMax: "2020-12-31" },
    "U-10": { lahirMin: "2017-01-01", lahirMax: "2018-12-31" },
    "U-12": { lahirMin: "2015-01-01", lahirMax: "2016-12-31" }
  },
  minPemain: 7,
  maxPemain: 14,
  maxPemainAkun: 100,   // batas pemain tersimpan per akun (menu Pemain)
  // Official tim (opsional): ID card hanya dicetak untuk yang diisi & disetujui panitia
  officials: { pelatih: 1, asisten_pelatih: 2 },

  // Info pembayaran yang tampil ke sekolah. Kosongkan jika belum ada.
  biayaPendaftaran: "Rp1.500.000 per tim (per kategori umur)",
  rekening: { bank: "", nomor: "", atasNama: "" },
  waPanitia: "",                 // contoh: "6281234567890"

  // ---------- Pertandingan & bagan ----------
  // Kompetisi yang bisa dibuat di panel admin → Pertandingan. "kota: true" = per kota.
  kompetisiPertandingan: [
    { nama: "Regional Series", kota: true },
    { nama: "Gladiator Community Shield", kota: false },
    { nama: "Parent Cup", kota: false },
    { nama: "SFL Super Cup", kota: false },
    { nama: "Grand Champions", kota: false }
  ],
  // Jenis event di Kalender event (akun tim)
  kompetisiEvent: ["Regional Series", "Gladiator Community Shield", "Parent Cup", "Grand Champions"],
  // Nilai awal jadwal otomatis (bisa diubah per kompetisi). hari = 1 atau 2 hari; durasi = menit per laga termasuk jeda.
  jadwalDefault: { hari: 2, jam1: "07:30", jam2: "07:30", durasi: 25, lapangan: 2 }
};
