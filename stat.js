/* =====================================================================
   STATISTIK PENGUNJUNG SFL (GoatCounter: gratis, tanpa cookie, tanpa data pribadi)
   Isi KODE dengan kode akun GoatCounter (mis. "sfliga" untuk sfliga.goatcounter.com).
   Kosong = statistik mati. Hanya berjalan di sfliga.com (bukan saat uji lokal).
   Dipasang di halaman publik saja: beranda, FAQ, Kebijakan Privasi, 404, dan
   halaman masuk Akun Tim (alamat setelah tanda # tidak pernah dikirim).
   Panel Admin, panel LO dan halaman cek QR sengaja TIDAK dipasangi.
   ===================================================================== */
(function () {
  var KODE = "sfliga";
  if (!KODE || location.hostname !== "sfliga.com") return;

  var s = document.createElement("script");
  s.async = true;
  s.src = "https://gc.zgo.at/count.js";
  s.setAttribute("data-goatcounter", "https://" + KODE + ".goatcounter.com/count");
  document.head.appendChild(s);

  // Klik penting dihitung sebagai "event" (tidak menyimpan siapa yang klik).
  function jenis(el) {
    var h = el.getAttribute("href") || "";
    if (/\/portal\/#daftar/.test(h)) return "klik-daftar-akun";
    if (/^\/portal\/?$/.test(h)) return "klik-masuk-akun";
    if (/wa\.me/.test(h)) return "klik-whatsapp";
    if (/instagram\.com/.test(h)) return "klik-instagram";
    if (/^\/faq\/?$/.test(h)) return "klik-faq";
    if (el.id === "partnerBtn") return "klik-partner";
    if (el.closest && el.closest("#hlPlay")) return "putar-video-highlight";
    return null;
  }
  document.addEventListener("click", function (e) {
    var el = e.target && e.target.closest ? e.target.closest("a,button") : null;
    if (!el) return;
    var ev = jenis(el);
    if (ev && window.goatcounter && window.goatcounter.count) {
      window.goatcounter.count({ path: ev, title: ev, event: true });
    }
  }, true);
})();
