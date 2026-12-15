/* ID card SFL fisik: depan + belakang, ukuran kartu standar 85,6 × 54 mm.
   Dua desain: "lanskap" (seperti KTP, mendatar) dan "potret" (tegak, untuk lanyard). Pilihan aktif: CFG.idcardDesain.
   Kartu berlaku SATU MUSIM untuk semua event yang diikuti tim, jadi tidak mencantumkan nama event.
   Hanya sekolah yang mengunduh/mencetak kartunya sendiri dari Akun Tim (panitia tidak mencetak).
   window.SFLCARD.front(item) / back(item) → HTML satu sisi; .print(items, wadah, judul) → lembar A4 siap cetak bolak-balik.
   item: { nama, sekolah, kategori, event, season, foto, peran (null = pemain | "pelatih" | "asisten_pelatih"), no, kode, qr }
   Semua kelas berawalan "c-" supaya tidak bentrok dengan gaya halaman. */
(function () {
  const X = () => window.SFLX;
  const esc = (v) => String(v ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const PERAN = { pelatih: "PELATIH", asisten_pelatih: "ASISTEN PELATIH" };
  const CSS = `
.sfc{width:54mm;height:85.6mm;position:relative;overflow:hidden;border-radius:3mm;background:#fff;color:#0b2547;font-family:Archivo,system-ui,sans-serif;
  -webkit-print-color-adjust:exact;print-color-adjust:exact;box-sizing:border-box;flex:none;text-align:left;line-height:1.2}
.sfc *{box-sizing:border-box;margin:0}
.sfc .c-top{position:absolute;left:0;right:0;top:0;height:33mm;z-index:0;background:linear-gradient(160deg,#2a6df0 0%,#1d5ad6 45%,#0b2547 100%);overflow:hidden}
.sfc .c-top::before{content:"";position:absolute;right:-9mm;top:-9mm;width:30mm;height:30mm;border-radius:50%;border:.5mm solid rgba(212,255,26,.35)}
.sfc .c-top::after{content:"";position:absolute;left:-6mm;bottom:5mm;width:70mm;height:3.2mm;background:#d4ff1a;transform:rotate(-8deg)}
.sfc .c-brand{position:absolute;left:3.2mm;top:3mm;display:flex;align-items:center;gap:1.8mm;z-index:2}
.sfc .c-lg{width:9mm;height:9mm;border-radius:2mm;background:#d4ff1a;color:#0b2547;display:grid;place-items:center;font:3.3mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:-.1mm}
.sfc .c-bt{color:#fff;font:1.7mm/1.2 "Archivo Black",Archivo,sans-serif;letter-spacing:.15mm}
.sfc .c-bt b{display:block;font:3.3mm/1 "Bagel Fat One","Archivo Black",sans-serif;color:#d4ff1a;letter-spacing:.1mm;margin-top:.4mm}
.sfc .c-kat{position:absolute;right:3mm;top:3.2mm;z-index:2;font:5.2mm/1 "Archivo Black",Archivo,sans-serif;color:#d4ff1a;letter-spacing:-.1mm}
.sfc.c-of .c-kat{color:#0b2547}
.sfc .c-role{position:absolute;left:50%;transform:translateX(-50%);top:47mm;z-index:4;white-space:nowrap;border:.5mm solid #fff;background:#d4ff1a;color:#0b2547;border-radius:99mm;padding:.8mm 2.2mm;font:1.85mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm}
.sfc .c-ph{position:absolute;left:13mm;top:14mm;width:28mm;height:35mm;object-fit:cover;border-radius:3mm;border:.8mm solid #fff;background:#dbe3f1;z-index:2;box-shadow:0 1mm 3mm rgba(11,37,71,.25);display:block}
.sfc .c-no{position:absolute;left:36mm;top:37mm;z-index:3;width:10.5mm;height:10.5mm;border-radius:50%;background:#0b2547;border:.7mm solid #d4ff1a;color:#d4ff1a;display:grid;place-items:center;font:4.2mm/1 "Archivo Black",Archivo,sans-serif}
.sfc .c-bd{position:absolute;left:0;right:0;top:52.6mm;padding:0 3.5mm;text-align:center;z-index:2}
.sfc .c-nm{font:3.5mm/1.1 "Archivo Black",Archivo,sans-serif;text-transform:uppercase;overflow-wrap:anywhere;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.sfc .c-nm.c-s{font-size:2.9mm}
.sfc .c-sc{font-size:2.35mm;font-weight:700;color:#3d5a96;margin-top:1mm;line-height:1.15;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.sfc .c-ib{display:flex;justify-content:center;gap:1.6mm;margin-top:2mm}
.sfc .c-ib span{min-width:15mm;border-radius:1.4mm;padding:.9mm 1.6mm;background:#eef2f9;font:2.6mm/1 "Archivo Black",Archivo,sans-serif;color:#0b2547}
.sfc .c-ib i{display:block;font:normal 1.35mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm;color:#3d5a96;margin-bottom:.6mm}
.sfc .c-ch{display:flex;justify-content:center;gap:1.2mm;margin-top:1.6mm;flex-wrap:wrap}
.sfc .c-ch span{border-radius:1mm;padding:.6mm 1.5mm;font:1.9mm/1.1 "Archivo Black",Archivo,sans-serif;background:#eef2f9;color:#0b2547}
.sfc .c-ch .c-k{background:#0b2547;color:#d4ff1a}
.sfc .c-ft{position:absolute;left:0;right:0;bottom:0;height:7.5mm;z-index:2;background:#0b2547;color:#fff;display:flex;align-items:center;justify-content:space-between;padding:0 3.2mm;font:1.8mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.15mm}
.sfc .c-ft b{color:#d4ff1a;font-size:2.2mm}
/* official: warna lime Tuzuu */
.sfc.c-of .c-top{background:linear-gradient(160deg,#e6ff6a 0%,#d4ff1a 45%,#9fc400 100%)}
.sfc.c-of .c-top::before{border-color:rgba(11,37,71,.25)}
.sfc.c-of .c-top::after{background:#1d5ad6}
.sfc.c-of .c-bt{color:#0b2547}.sfc.c-of .c-bt b{color:#1d5ad6}.sfc.c-of .c-lg{background:#0b2547;color:#d4ff1a}
.sfc.c-of .c-role{background:#0b2547;color:#d4ff1a}
.sfc.c-of .c-ft{background:#d4ff1a;color:#0b2547}.sfc.c-of .c-ft b{color:#1d5ad6}
/* belakang */
.sfc.c-bk{background:#0b2547;color:#fff;text-align:center}
.sfc.c-bk.c-of{background:#16330a}
.sfc .c-fld{position:absolute;left:0;top:0;width:100%;height:100%;opacity:.16}
.sfc .c-hd{position:relative;padding-top:4mm;font:4mm/1 "Bagel Fat One","Archivo Black",sans-serif;color:#d4ff1a;letter-spacing:.1mm}
.sfc .c-sub{position:relative;font:1.65mm/1.2 "Archivo Black",Archivo,sans-serif;letter-spacing:.25mm;color:#c9d6f5;margin-top:.8mm}
.sfc .c-qb{position:relative;margin:2.4mm auto 0;width:30mm;height:30mm;background:#fff;border-radius:2.5mm;padding:1.6mm;border:.7mm solid #d4ff1a}
.sfc .c-qb svg{width:100%;height:100%;display:block}
.sfc .c-kd{position:relative;margin-top:1.4mm;font:2.6mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.3mm}
.sfc .c-ins{position:relative;margin:1.5mm 3.5mm 0;font-size:1.9mm;line-height:1.3;color:#dfe7fb}
.sfc .c-ins b{color:#d4ff1a}
.sfc .c-ul{position:relative;list-style:none;margin:1.3mm 3.5mm 0;padding:0;text-align:left;font-size:1.65mm;line-height:1.28;color:#c9d6f5;display:grid;gap:.4mm}
.sfc .c-ul li{padding-left:2.4mm;position:relative}
.sfc .c-ul li::before{content:"";position:absolute;left:0;top:.7mm;width:1.2mm;height:1.2mm;border-radius:50%;background:#d4ff1a}
.sfc .c-mas{position:absolute;left:0;right:0;bottom:6.6mm;display:flex;justify-content:center;align-items:flex-end;gap:1mm}
.sfc .c-mas img{height:9.5mm;width:auto;display:block}
.sfc.c-bk .c-ft{background:#d4ff1a;color:#0b2547;justify-content:center;gap:2.5mm;height:6.2mm}

/* ===== desain LANSKAP (seperti KTP) 85,6 × 54 mm — gaya ceria anak, font website ===== */
.sfl{width:85.6mm;height:54mm;position:relative;overflow:hidden;border-radius:3.4mm;color:#0b2547;font-family:Archivo,system-ui,sans-serif;
  -webkit-print-color-adjust:exact;print-color-adjust:exact;box-sizing:border-box;flex:none;text-align:left;line-height:1.2;
  background:radial-gradient(circle at 12% 88%,rgba(212,255,26,.55) 0 1.1mm,transparent 1.2mm),radial-gradient(circle at 46% 9%,rgba(42,109,240,.25) 0 .8mm,transparent .9mm),
    radial-gradient(circle at 58% 80%,rgba(255,138,128,.45) 0 .9mm,transparent 1mm),radial-gradient(circle at 93% 30%,rgba(42,109,240,.22) 0 1.3mm,transparent 1.4mm),
    linear-gradient(160deg,#eef6ff 0%,#dfeeff 100%)}
.sfl *{box-sizing:border-box;margin:0}
.sfl .l-blob{position:absolute;right:-14mm;bottom:-20mm;width:52mm;height:46mm;border-radius:50%;background:#d4ff1a}
.sfl .l-blob2{position:absolute;right:-6mm;bottom:-24mm;width:40mm;height:36mm;border-radius:50%;background:#bdf000}
.sfl .l-hd{position:absolute;left:3.2mm;top:2.8mm;display:flex;align-items:center;gap:1.6mm;z-index:3}
.sfl .l-lg{width:7.4mm;height:7.4mm;border-radius:2.2mm;background:#1d5ad6;color:#d4ff1a;display:grid;place-items:center;font:2.7mm/1 "Bagel Fat One","Archivo Black",sans-serif;transform:rotate(-6deg);box-shadow:.5mm .5mm 0 #0b2547}
.sfl .l-tt{font:1.5mm/1.1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm;color:#3d5a96}
.sfl .l-tt b{display:block;font:3.3mm/1 "Bagel Fat One","Archivo Black",sans-serif;color:#1d5ad6;letter-spacing:.05mm;margin-top:.3mm}
.sfl .l-tag{position:absolute;left:31mm;top:11.6mm;z-index:3;background:#0b2547;color:#fff;border-radius:99mm;padding:.75mm 2mm;font:1.65mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.25mm}
.sfl .l-kat{position:absolute;right:3.2mm;top:2.4mm;z-index:3;width:13mm;height:13mm;border-radius:50%;background:#ff8a80;background:linear-gradient(140deg,#ffb36b,#ff6f91);color:#fff;
  display:grid;place-items:center;font:3.9mm/1 "Bagel Fat One","Archivo Black",sans-serif;transform:rotate(10deg);border:.6mm dashed #fff;box-shadow:0 0 0 .5mm #ff6f91}
.sfl .l-phw{position:absolute;left:4mm;top:12.6mm;width:23.5mm;height:29.5mm;z-index:2;transform:rotate(-4deg);background:#fff;border-radius:2.4mm;padding:1.1mm;box-shadow:.7mm .9mm 0 rgba(11,37,71,.18)}
.sfl .l-ph{width:100%;height:100%;object-fit:cover;border-radius:1.6mm;background:#cfdcf3;display:block}
.sfl .l-tape{position:absolute;left:7mm;top:-1.6mm;width:9mm;height:3.2mm;background:rgba(212,255,26,.85);transform:rotate(6deg);border-radius:.4mm}
.sfl .l-no{position:absolute;left:20.5mm;top:35.2mm;z-index:4;width:9mm;height:9mm;border-radius:50%;background:#fff;border:.7mm solid #0b2547;color:#0b2547;display:grid;place-items:center;
  font:3.8mm/1 "Bagel Fat One","Archivo Black",sans-serif;box-shadow:.5mm .5mm 0 #0b2547}
.sfl .l-bd{position:absolute;left:31mm;right:4mm;top:16mm;z-index:3}
.sfl .l-nm{font:4.3mm/1.02 "Bagel Fat One","Archivo Black",sans-serif;color:#0b2547;letter-spacing:.05mm;overflow-wrap:anywhere;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.sfl .l-nm.l-s{font-size:3.5mm}
.sfl .l-sc{margin-top:1.1mm;font:700 2.3mm/1.15 Archivo,sans-serif;color:#3d5a96;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;max-width:32mm}
.sfl .l-chips{display:flex;flex-wrap:wrap;gap:1mm;margin-top:1.6mm;max-width:31mm}
.sfl .l-chips span{border-radius:99mm;padding:.75mm 1.8mm;font:1.85mm/1 "Archivo Black",Archivo,sans-serif;background:#fff;color:#0b2547;border:.35mm solid #0b2547}
.sfl .l-chips .l-c1{background:#1d5ad6;color:#fff;border-color:#1d5ad6}
.sfl .l-mas{position:absolute;right:1.5mm;bottom:5.2mm;height:22mm;width:auto;z-index:2;display:block}
.sfl .l-ft{position:absolute;left:0;right:0;bottom:0;height:5.6mm;z-index:3;background:#0b2547;display:flex;align-items:center;justify-content:space-between;padding:0 3.4mm;
  font:1.6mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm;color:#c9d6f5}
.sfl .l-ft b{font:2.3mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.35mm;color:#d4ff1a}
/* official: nuansa lime Tuzuu */
.sfl.l-of{background:radial-gradient(circle at 12% 88%,rgba(42,109,240,.35) 0 1.1mm,transparent 1.2mm),radial-gradient(circle at 46% 9%,rgba(29,90,214,.25) 0 .8mm,transparent .9mm),
    radial-gradient(circle at 58% 80%,rgba(255,138,128,.45) 0 .9mm,transparent 1mm),radial-gradient(circle at 93% 30%,rgba(29,90,214,.2) 0 1.3mm,transparent 1.4mm),linear-gradient(160deg,#f7ffd9 0%,#ecffb0 100%)}
.sfl.l-of .l-blob{background:#2a6df0}.sfl.l-of .l-blob2{background:#1d5ad6}
.sfl.l-of .l-lg{background:#0b2547}
.sfl.l-of .l-tag{background:#1d5ad6}
.sfl.l-of .l-tape{background:rgba(42,109,240,.55)}
.sfl.l-of .l-chips .l-c1{background:#0b2547;border-color:#0b2547;color:#d4ff1a}
.sfl.l-of .l-ft{background:#1d5ad6}
/* belakang: maskot memegang papan QR */
.sfl.l-bk{background:radial-gradient(circle at 10% 20%,rgba(255,255,255,.22) 0 1.2mm,transparent 1.3mm),radial-gradient(circle at 88% 14%,rgba(255,255,255,.18) 0 1.8mm,transparent 1.9mm),
    radial-gradient(circle at 20% 55%,rgba(212,255,26,.5) 0 .7mm,transparent .8mm),radial-gradient(circle at 80% 52%,rgba(255,255,255,.25) 0 .9mm,transparent 1mm),
    linear-gradient(180deg,#2f78ff 0%,#1d5ad6 55%,#174bb8 100%);color:#fff}
.sfl.l-bk.l-of{background:radial-gradient(circle at 10% 20%,rgba(255,255,255,.35) 0 1.2mm,transparent 1.3mm),radial-gradient(circle at 88% 14%,rgba(255,255,255,.3) 0 1.8mm,transparent 1.9mm),
    linear-gradient(180deg,#e9ff7a 0%,#d4ff1a 60%,#b9e600 100%);color:#0b2547}
.sfl .l-grass{position:absolute;left:0;right:0;bottom:0;height:9.5mm;background:repeating-linear-gradient(90deg,#3db54a 0 6mm,#36a843 6mm 12mm);z-index:1}
.sfl .l-grass::before{content:"";position:absolute;left:-2mm;right:-2mm;top:-2.2mm;height:4.4mm;border-radius:50%;background:#3db54a}
.sfl .l-grass svg{position:absolute;inset:0;width:100%;height:100%}
.sfl .l-bh{position:absolute;left:0;right:0;top:2.6mm;text-align:center;z-index:2}
.sfl .l-bh h4{font:4.4mm/1 "Bagel Fat One","Archivo Black",sans-serif;color:#d4ff1a;letter-spacing:.1mm;text-shadow:.45mm .45mm 0 #0b2547}
.sfl.l-of .l-bh h4{color:#1d5ad6;text-shadow:.45mm .45mm 0 #fff}
.sfl .l-bh p{font:600 1.65mm/1.2 Archivo,sans-serif;margin-top:.5mm;opacity:.95}
.sfl .l-qb{position:absolute;left:26.3mm;top:10.6mm;width:33mm;height:36.2mm;z-index:2;background:#fff;border-radius:3mm;border:.9mm solid #0b2547;box-shadow:.8mm .8mm 0 #0b2547;text-align:center;padding:1.5mm 2mm 0}
.sfl .l-qb svg{width:26.5mm;height:26.5mm;display:block;margin:0 auto}
.sfl .l-kd{font:2.25mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.3mm;color:#0b2547;margin-top:1mm}
.sfl .l-sm{font:700 1.4mm/1.1 Archivo,sans-serif;color:#3d5a96;margin-top:.6mm}
.sfl .l-m1,.sfl .l-m2{position:absolute;z-index:3;display:block;width:auto}
.sfl .l-m1{left:4.2mm;bottom:2.4mm;height:27mm}
.sfl .l-m2{right:2.6mm;bottom:2.6mm;height:25.5mm;transform:scaleX(-1)}
.sfl .l-bf{position:absolute;left:0;right:0;bottom:.9mm;z-index:4;text-align:center;font:1.65mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.25mm;color:#fff;text-shadow:0 .3mm 0 rgba(0,0,0,.25)}
.sfl .l-rl{position:absolute;left:3mm;top:11mm;width:20mm;z-index:2;font:600 1.45mm/1.25 Archivo,sans-serif}
/* lembar cetak lanskap: 2 × 4 kartu */
.sfc-root .sfc-page.ls{grid-template-columns:repeat(2,85.6mm);grid-auto-rows:54mm;gap:9mm 8mm}
.sfc-root .sfc-page .sfl{outline:.15mm dashed #9aa7c2;outline-offset:.6mm}
/* lembar cetak A4: 3 × 3 kartu, halaman depan lalu belakang (baris dicerminkan untuk cetak bolak-balik) */
.sfc-root .sfc-page{width:178mm;margin:0 auto;padding:6mm 0;display:grid;grid-template-columns:repeat(3,54mm);grid-auto-rows:85.6mm;gap:5mm 8mm;justify-content:center;align-content:start}
.sfc-root .sfc-page .sfc{outline:.15mm dashed #9aa7c2;outline-offset:.6mm}
.sfc-root .sfc-cap{width:178mm;margin:4mm auto 0;font:600 3mm Archivo,sans-serif;color:#3d5a96}
.sfc-root .sfc-gap{visibility:hidden}
@media print{@page{size:A4 portrait;margin:8mm}
  body>*:not(.sfc-root){display:none!important}.sfc-root{display:block!important}
  .sfc-root .sfc-sheet{height:279mm;overflow:hidden;page-break-after:always;break-after:page}
  .sfc-root .sfc-sheet:last-child{page-break-after:auto;break-after:auto}
  .sfc-root .sfc-page{padding:0}.sfc-root .sfc-cap{display:none}}
`;
  function css() {
    if (document.getElementById("sfc-css")) return;
    const st = document.createElement("style"); st.id = "sfc-css"; st.textContent = CSS; document.head.append(st);
  }
  const FIELD = `<svg class="c-fld" viewBox="0 0 54 85.6" preserveAspectRatio="none" aria-hidden="true"><g fill="none" stroke="#d4ff1a" stroke-width=".35">
    <rect x="3" y="3" width="48" height="79.6" rx="1"/><line x1="3" y1="42.8" x2="51" y2="42.8"/><circle cx="27" cy="42.8" r="8"/>
    <rect x="15" y="3" width="24" height="9"/><rect x="15" y="73.6" width="24" height="9"/></g></svg>`;

  const desain = () => (window.SFLX && window.SFLX.CFG && window.SFLX.CFG.idcardDesain) || "lanskap";
  function frontL(p) {
    const of = !!p.peran, panjang = String(p.nama).length > 20;
    return `<div class="sfl ${of ? "l-of" : ""}"><span class="l-blob"></span><span class="l-blob2"></span>
      <div class="l-hd"><span class="l-lg">SFL</span><span class="l-tt">STUDENT FOOTBALL LEAGUE<b>Junior ${esc(p.season)}</b></span></div>
      <span class="l-kat">${esc(p.kategori)}</span>
      <span class="l-tag">${of ? esc(PERAN[p.peran] || "OFFICIAL") : "KARTU PEMAIN"}</span>
      <div class="l-phw"><span class="l-tape"></span>${p.foto ? `<img class="l-ph" src="${esc(p.foto)}" alt="">` : `<span class="l-ph"></span>`}</div>
      ${!of && p.no ? `<span class="l-no">${esc(p.no)}</span>` : ""}
      <div class="l-bd"><div class="l-nm ${panjang ? "l-s" : ""}">${esc(p.nama)}</div>
        <div class="l-sc">${esc(p.sekolah)}</div>
        <div class="l-chips"><span class="l-c1">${esc(p.kategori)}</span>${!of && p.no ? `<span>No. ${esc(p.no)}</span>` : ""}<span>Musim ${esc(p.season)}</span></div></div>
      <img class="l-mas" src="/img/maskot/${of ? "monster-sapa" : "tetes-bola"}.webp" alt="">
      <div class="l-ft"><span>ID</span><b>${esc(p.kode || "-")}</b><span>${of ? "OFFICIAL" : "PLAYER"}</span></div></div>`;
  }
  const GRASS = `<svg viewBox="0 0 85.6 9.5" preserveAspectRatio="none" aria-hidden="true"><g fill="none" stroke="rgba(255,255,255,.55)" stroke-width=".3">
    <line x1="0" y1="2" x2="85.6" y2="2"/><path d="M36.8 2 a6 6 0 0 0 12 0"/></g></svg>`;
  function backL(p) {
    const qr = p.qr && X().qrSvg ? X().qrSvg(X().qrUrl(p.qr)) : "";
    return `<div class="sfl l-bk ${p.peran ? "l-of" : ""}">
      <div class="l-bh"><h4>Scan aku, ya!</h4><p>di meja registrasi setiap hari pertandingan</p></div>
      <div class="l-qb">${qr}<div class="l-kd">${esc(p.kode || "-")}</div><div class="l-sm">Berlaku seluruh musim ${esc(p.season)}</div></div>
      <div class="l-grass">${GRASS}</div>
      <img class="l-m1" src="/img/maskot/monster-sapa.webp" alt=""><img class="l-m2" src="/img/maskot/tetes-sapa.webp" alt="">
      <div class="l-bf">sfliga.com · @sfleaguee</div></div>`;
  }
  function front(p, d) { return (d || desain()) === "potret" ? frontP(p) : frontL(p); }
  function back(p, d) { return (d || desain()) === "potret" ? backP(p) : backL(p); }
  function frontP(p) {
    const of = !!p.peran;
    return `<div class="sfc ${of ? "c-of" : ""}">
      <div class="c-top"></div>
      <div class="c-brand"><span class="c-lg">SFL</span><span class="c-bt">STUDENT FOOTBALL LEAGUE<b>JUNIOR ${esc(p.season)}</b></span></div>
      <span class="c-kat">${esc(p.kategori)}</span>
      <span class="c-role">${of ? esc(PERAN[p.peran] || "OFFICIAL") : "PEMAIN"}</span>
      ${p.foto ? `<img class="c-ph" src="${esc(p.foto)}" alt="">` : `<span class="c-ph"></span>`}
      ${!of && p.no ? `<span class="c-no">${esc(p.no)}</span>` : ""}
      <div class="c-bd"><div class="c-nm ${String(p.nama).length > 22 ? "c-s" : ""}">${esc(p.nama)}</div>
        <div class="c-sc">${esc(p.sekolah)}</div>
        <div class="c-ib"><span><i>KATEGORI</i>${esc(p.kategori)}</span><span><i>MUSIM</i>${esc(p.season)}</span></div></div>
      <div class="c-ft"><span>ID</span><b>${esc(p.kode || "-")}</b><span>${of ? "OFFICIAL" : "PLAYER"}</span></div></div>`;
  }
  function backP(p) {
    const qr = p.qr && X().qrSvg ? X().qrSvg(X().qrUrl(p.qr)) : "";
    return `<div class="sfc c-bk ${p.peran ? "c-of" : ""}">${FIELD}
      <div class="c-hd">SFL ${esc(p.season)}</div><div class="c-sub">KARTU IDENTITAS ${p.peran ? "OFFICIAL" : "PEMAIN"}</div>
      <div class="c-qb">${qr}</div>
      <div class="c-kd">${esc(p.kode || "-")}</div>
      <p class="c-ins">Tunjukkan & <b>scan di meja registrasi</b> setiap hari pertandingan.</p>
      <ul class="c-ul"><li>Hanya berlaku untuk pemilik kartu; foto dicocokkan panitia.</li><li>Berlaku seluruh musim ${esc(p.season)} untuk semua event yang diikuti tim.</li><li>Bila menemukan kartu ini, serahkan ke panitia SFL.</li></ul>
      <div class="c-mas"><img src="/img/maskot/tetes-sapa.webp" alt=""><img src="/img/maskot/monster-sapa.webp" alt=""></div>
      <div class="c-ft"><span>sfliga.com</span><span>@sfleaguee</span></div></div>`;
  }
  async function print(items, wadah, judul, d) {
    css(); d = d || desain();
    const ls = d !== "potret", per = ls ? 8 : 9, kol = ls ? 2 : 3, cls = ls ? "sfc-page ls" : "sfc-page", gap = `<div class="${ls ? "sfl" : "sfc"} sfc-gap"></div>`;
    let root = wadah;
    if (!root) { root = document.getElementById("sfc-print") || Object.assign(document.createElement("div"), { id: "sfc-print" }); document.body.append(root); }
    root.classList.add("sfc-root"); root.style.display = "none";
    const pages = [];
    for (let i = 0; i < items.length; i += per) {
      const g = items.slice(i, i + per), n = Math.ceil(g.length / kol) * kol;
      const pad = [...g, ...Array(n - g.length).fill(null)];
      // belakang: tiap baris dibalik kiri-kanan supaya pas saat kertas dibalik di sisi panjang
      const rows = []; for (let r = 0; r < n; r += kol) rows.push(pad.slice(r, r + kol).reverse());
      const hal = Math.floor(i / per) + 1;
      pages.push(`<section class="sfc-sheet"><p class="sfc-cap">${esc(judul || "ID card SFL")} · lembar ${hal} · DEPAN</p><div class="${cls}">${g.map((p) => front(p, d)).join("")}</div></section>`);
      pages.push(`<section class="sfc-sheet"><p class="sfc-cap">Lembar ${hal} · BELAKANG (cetak bolak-balik, balik di sisi panjang)</p><div class="${cls}">${rows.flat().map((p) => p ? back(p, d) : gap).join("")}</div></section>`);
    }
    root.innerHTML = pages.join("");
    const imgs = [...root.querySelectorAll("img")];
    await Promise.all(imgs.map((im) => im.complete ? 0 : new Promise((r) => { im.onload = im.onerror = r; })));
    if (document.fonts && document.fonts.ready) await document.fonts.ready;
    window.print();
  }
  window.SFLCARD = { css, front, back, print, desain };
})();
