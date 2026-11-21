/* =====================================================================
   PENGATURAN PORTAL SFL — ubah di sini, portal & admin otomatis mengikuti.
   ===================================================================== */
window.SFL_PORTAL = {
  // Dari Supabase → Project Settings → API. "anon public key" aman ditaruh di sini.
  // JANGAN PERNAH menaruh "service_role key" di file ini.
  supabaseUrl: "https://kedbogobcdmlnovffxhi.supabase.co",
  supabaseAnonKey: "sb_publishable_Ec-_IoAdGQuc4M0nq3erxA_L2opEfuh",

  season: 2027,
  kompetisi: "Regional Series",
  kota: ["Jakarta", "Bogor", "Depok", "Tangerang"],

  // Batas umur: pemain harus lahir PADA atau SETELAH tanggal ini (konfirmasi ke regulasi SFL).
  kategori: {
    "U-8":  { lahirMin: "2019-01-01" },
    "U-10": { lahirMin: "2017-01-01" },
    "U-12": { lahirMin: "2015-01-01" }
  },
  minPemain: 7,
  maxPemain: 15,

  // Info pembayaran yang tampil ke sekolah. Kosongkan jika belum ada.
  biayaPendaftaran: "",          // contoh: "Rp 1.500.000 per tim"
  rekening: { bank: "", nomor: "", atasNama: "" },
  waPanitia: "",                 // contoh: "6281234567890"

  // ---------- Pertandingan & bagan ----------
  // Kompetisi yang bisa dibuat di panel admin → Pertandingan. "kota: true" = per kota.
  kompetisiPertandingan: [
    { nama: "Regional Series", kota: true },
    { nama: "SFL Super Cup", kota: false },
    { nama: "Grand Champions", kota: false }
  ],
  // Nilai awal jadwal otomatis (bisa diubah per kompetisi). hari = 1 atau 2 hari; durasi = menit per laga termasuk jeda.
  jadwalDefault: { hari: 2, jam1: "07:30", jam2: "07:30", durasi: 25, lapangan: 2 }
};
