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

/* ===== desain LANSKAP 85,6 × 54 mm — modern (gelap, lampu stadion, foto besar) tapi ceria: maskot, stiker, konfeti ===== */
.sfl{width:85.6mm;height:54mm;position:relative;overflow:hidden;border-radius:3.4mm;color:#fff;font-family:Archivo,system-ui,sans-serif;
  -webkit-print-color-adjust:exact;print-color-adjust:exact;box-sizing:border-box;flex:none;text-align:left;line-height:1.2;
  background:radial-gradient(circle at 6% 92%,#d4ff1a 0 .55mm,transparent .65mm),radial-gradient(circle at 47% 30%,#ff8fa8 0 .5mm,transparent .6mm),
    radial-gradient(circle at 15% 47%,rgba(255,255,255,.7) 0 .4mm,transparent .5mm),radial-gradient(circle at 52% 12%,#d4ff1a 0 .45mm,transparent .55mm),
    radial-gradient(ellipse 36mm 26mm at 82% 6%,rgba(160,200,255,.55),transparent 70%),radial-gradient(ellipse 30mm 22mm at 30% 0%,rgba(42,109,240,.55),transparent 70%),
    linear-gradient(125deg,#071a36 0%,#0b2547 40%,#163f8f 78%,#1d5ad6 100%)}
.sfl *{box-sizing:border-box;margin:0}
.sfl .l-st{position:absolute;z-index:1;width:30mm;height:1.3mm;background:#d4ff1a;transform:rotate(-38deg);border-radius:1mm}
.sfl .l-st.a{left:-9mm;top:5mm}.sfl .l-st.b{left:-9mm;top:8.6mm;height:.6mm;opacity:.8}
.sfl .l-st.c{right:-5mm;bottom:2.6mm;width:12mm;z-index:5}.sfl .l-st.d{right:-5mm;bottom:.4mm;width:12mm;height:.6mm;opacity:.8;z-index:5}
.sfl .l-em{position:absolute;left:4.4mm;top:4.6mm;height:15.5mm;width:auto;z-index:3;transform:rotate(-5deg);filter:drop-shadow(.5mm .6mm 0 rgba(0,0,0,.35))}
.sfl .l-hd{position:absolute;left:21.6mm;top:6.2mm;right:30mm;z-index:3}
.sfl .l-hd i{display:block;font:normal 1.5mm/1.1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm;color:#c9d6f5}
.sfl .l-hd b{display:block;font:4.3mm/1 "Bagel Fat One","Archivo Black",sans-serif;color:#d4ff1a;margin-top:.5mm;text-shadow:.4mm .4mm 0 #071a36}
.sfl .l-hd small{display:block;font:1.15mm/1.2 "Archivo Black",Archivo,sans-serif;letter-spacing:.05mm;color:#fff;margin-top:1mm;white-space:nowrap}
.sfl .l-hd small span{color:#d4ff1a}
.sfl .l-tg{display:flex;gap:1.2mm;align-items:center;margin-top:1.6mm}
.sfl .l-kat{background:linear-gradient(140deg,#ffb36b,#ff6f91);color:#fff;border-radius:99mm;padding:.8mm 2.2mm;font:2.6mm/1 "Bagel Fat One","Archivo Black",sans-serif;transform:rotate(-4deg);box-shadow:.4mm .4mm 0 #071a36}
.sfl .l-role{background:#fff;color:#0b2547;border-radius:99mm;padding:.8mm 2mm;font:1.6mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm}
.sfl .l-phw{position:absolute;right:3.4mm;top:4.2mm;width:26mm;height:31.6mm;z-index:4;border-radius:4mm 4mm 2.4mm 2.4mm;border:.8mm solid #d4ff1a;background:#cfdcf3;overflow:hidden;
  box-shadow:0 0 0 .6mm #071a36,0 0 4mm rgba(212,255,26,.45)}
.sfl .l-ph{width:100%;height:100%;object-fit:cover;display:block}
.sfl .l-phw.l-cut{background:radial-gradient(circle at 18% 22%,#d4ff1a 0 .5mm,transparent .6mm),radial-gradient(circle at 84% 30%,rgba(255,255,255,.8) 0 .45mm,transparent .55mm),
  radial-gradient(circle at 76% 12%,#ff8fa8 0 .5mm,transparent .6mm),radial-gradient(ellipse 22mm 16mm at 50% 34%,rgba(212,255,26,.38),transparent 70%),
  radial-gradient(ellipse 30mm 14mm at 50% 0%,rgba(190,215,255,.7),transparent 70%),linear-gradient(180deg,#3a82ff 0%,#1d5ad6 55%,#123a80 100%)}
.sfl .l-phw.l-cut .l-ph{object-fit:cover;object-position:50% 40%}
.sfl .l-star{position:absolute;z-index:5;color:#d4ff1a;font:3mm/1 Archivo,sans-serif}
.sfl .l-star.a{right:27.4mm;top:4.4mm;transform:rotate(-12deg)}.sfl .l-star.b{right:2.4mm;top:34.8mm;font-size:2.4mm;color:#ff8fa8}
.sfl .l-mas{position:absolute;left:39.5mm;top:22.6mm;height:13.5mm;width:auto;z-index:2}
.sfl .l-pn{position:absolute;left:3.2mm;right:3.2mm;top:33.2mm;height:14.6mm;z-index:3;border-radius:3mm;background:linear-gradient(100deg,rgba(7,26,54,.96),rgba(18,58,128,.92));
  border:.4mm solid rgba(212,255,26,.9);display:flex;align-items:center;gap:2.2mm;padding:0 2.4mm}
.sfl .l-lgw{width:10.5mm;height:10.5mm;border-radius:50%;background:#fff;display:grid;place-items:center;overflow:hidden;flex:none;border:.5mm solid #d4ff1a}
.sfl .l-lgw img{width:86%;height:86%;object-fit:contain}
.sfl .l-lgw span{font:3mm/1 "Bagel Fat One","Archivo Black",sans-serif;color:#1d5ad6}
.sfl .l-dv{width:.3mm;height:9.5mm;background:rgba(212,255,26,.6);flex:none}
.sfl .l-nb{min-width:0;flex:1;max-width:33mm}
.sfl .l-nm{font:3.5mm/1.05 "Bagel Fat One","Archivo Black",sans-serif;color:#fff;overflow-wrap:anywhere;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.sfl .l-nm.l-s{font-size:2.9mm}
.sfl .l-sc{font:800 1.85mm/1.15 Archivo,sans-serif;color:#d4ff1a;margin-top:.7mm;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.sfl .l-no{position:absolute;right:5mm;top:37.4mm;z-index:5;text-align:right}
.sfl .l-no i{display:block;font:normal 1.35mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm;color:#c9d6f5}
.sfl .l-no b{display:block;font:6.8mm/.95 "Bagel Fat One","Archivo Black",sans-serif;color:#d4ff1a;text-shadow:.45mm .45mm 0 #071a36;margin-top:.3mm}
.sfl .l-no b.l-r{font-size:3mm;line-height:1.1;margin-top:.6mm}
.sfl .l-ft{position:absolute;left:0;right:0;bottom:0;height:5mm;z-index:4;background:#071a36;display:flex;align-items:center;gap:2mm;padding:0 4mm;
  font:1.55mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.2mm;color:#c9d6f5}
.sfl .l-ft b{font:2.2mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.35mm;color:#d4ff1a}
.sfl .l-ft em{margin-left:auto;font-style:normal;margin-right:7mm}
/* official: panel & aksen lime (beda warna dari pemain, mudah dikenali panitia) */
.sfl.l-of .l-pn{background:linear-gradient(100deg,#e6ff6a,#d4ff1a);border-color:#fff}
.sfl.l-of .l-nm{color:#0b2547}.sfl.l-of .l-sc{color:#1d5ad6}.sfl.l-of .l-dv{background:rgba(11,37,71,.4)}
.sfl.l-of .l-lgw{border-color:#0b2547}
.sfl.l-of .l-no i{color:#0b2547}.sfl.l-of .l-no b{color:#0b2547;text-shadow:none}
.sfl.l-of .l-role{background:#d4ff1a}
.sfl.l-of .l-ft{background:#d4ff1a;color:#0b2547}.sfl.l-of .l-ft b{color:#1d5ad6}
/* belakang: maskot memegang papan QR di lapangan */
.sfl.l-bk{background:radial-gradient(circle at 10% 22%,rgba(255,255,255,.5) 0 .5mm,transparent .6mm),radial-gradient(circle at 90% 30%,#d4ff1a 0 .5mm,transparent .6mm),
    radial-gradient(circle at 76% 12%,#ff8fa8 0 .45mm,transparent .55mm),radial-gradient(ellipse 30mm 20mm at 12% 0%,rgba(160,200,255,.5),transparent 70%),
    radial-gradient(ellipse 30mm 20mm at 88% 0%,rgba(160,200,255,.5),transparent 70%),linear-gradient(180deg,#0b2547 0%,#163f8f 70%,#1d5ad6 100%)}
.sfl .l-grass{position:absolute;left:0;right:0;bottom:0;height:9.5mm;background:repeating-linear-gradient(90deg,#3db54a 0 6mm,#36a843 6mm 12mm);z-index:1}
.sfl .l-grass::before{content:"";position:absolute;left:-2mm;right:-2mm;top:-2.2mm;height:4.4mm;border-radius:50%;background:#3db54a}
.sfl .l-grass svg{position:absolute;inset:0;width:100%;height:100%}
.sfl .l-bh{position:absolute;left:0;right:0;top:4.8mm;text-align:center;z-index:2}
.sfl .l-bh h4{font:3.9mm/1 "Bagel Fat One","Archivo Black",sans-serif;color:#d4ff1a;letter-spacing:.1mm;text-shadow:.45mm .45mm 0 #071a36}
.sfl .l-bh p{font:600 1.45mm/1.2 Archivo,sans-serif;margin-top:.4mm;color:#dfe7fb}
.sfl .l-qb{position:absolute;left:26.3mm;top:11.2mm;width:33mm;height:35.6mm;z-index:2;background:#fff;border-radius:3mm;border:.9mm solid #d4ff1a;box-shadow:.8mm .8mm 0 #071a36;text-align:center;padding:1.3mm 2mm 0;color:#0b2547}
.sfl .l-qb svg{width:24mm;height:24mm;display:block;margin:0 auto}
.sfl .l-kd{font:2.2mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.3mm;color:#0b2547;margin-top:.9mm}
.sfl .l-sm{font:700 1.3mm/1.2 Archivo,sans-serif;color:#3d5a96;margin-top:.5mm}
.sfl .l-m1,.sfl .l-m2{position:absolute;z-index:3;display:block;width:auto}
.sfl .l-m1{left:4.2mm;bottom:2.4mm;height:27mm}
.sfl .l-m2{right:2.6mm;bottom:2.6mm;height:25.5mm;transform:scaleX(-1)}
.sfl .l-bf{position:absolute;left:0;right:0;bottom:.9mm;z-index:4;text-align:center;font:1.65mm/1 "Archivo Black",Archivo,sans-serif;letter-spacing:.25mm;color:#fff;text-shadow:0 .3mm 0 rgba(0,0,0,.25)}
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
    const of = !!p.peran, panjang = String(p.nama).length > 18, ini = (String(p.sekolah || "?").replace(/^(SD|SDN|SDIT|SDI|MI|SSB)\s+/i, "").match(/[A-Za-z0-9]+/g) || ["?"]).slice(0, 2).map((w) => w[0]).join("").toUpperCase();
    return `<div class="sfl ${of ? "l-of" : ""}"><span class="l-st a"></span><span class="l-st b"></span><span class="l-st c"></span><span class="l-st d"></span>
      <img class="l-em" src="/img/logo-sfl-junior.webp" alt="SFL">
      <div class="l-hd"><i>STUDENT FOOTBALL LEAGUE</i><b>Junior ${esc(p.season)}</b>
        <small>BERMAIN <span>•</span> BERSAING <span>•</span> BERPRESTASI</small>
        <div class="l-tg"><span class="l-kat">${esc(p.kategori)}</span><span class="l-role">${of ? esc(PERAN[p.peran] || "OFFICIAL") : "PEMAIN"}</span></div></div>
      <img class="l-mas" src="/img/maskot/${of ? "monster-sapa" : "tetes-sapa"}.webp" alt="">
      <div class="l-phw ${p.potong ? "l-cut" : ""}">${p.foto ? `<img class="l-ph" src="${esc(p.foto)}" alt="">` : ""}</div>
      <span class="l-star a">★</span><span class="l-star b">★</span>
      <div class="l-pn"><span class="l-lgw">${p.logo ? `<img src="${esc(p.logo)}" alt="">` : `<span>${esc(ini)}</span>`}</span><span class="l-dv"></span>
        <div class="l-nb"><div class="l-nm ${panjang ? "l-s" : ""}">${esc(p.nama)}</div><div class="l-sc">${esc(p.sekolah)}</div></div></div>
      <div class="l-no">${of ? `<i>PERAN</i><b class="l-r">${p.peran === "asisten_pelatih" ? "ASISTEN" : "PELATIH"}</b>` : `<i>NO. PUNGGUNG</i><b>${esc(p.no ?? "-")}</b>`}</div>
      <div class="l-ft"><span>ID</span><b>${esc(p.kode || "-")}</b><em>${of ? "OFFICIAL" : "PLAYER"} · MUSIM ${esc(p.season)}</em></div></div>`;
  }
  const GRASS = `<svg viewBox="0 0 85.6 9.5" preserveAspectRatio="none" aria-hidden="true"><g fill="none" stroke="rgba(255,255,255,.55)" stroke-width=".3">
    <line x1="0" y1="2" x2="85.6" y2="2"/><path d="M36.8 2 a6 6 0 0 0 12 0"/></g></svg>`;
  function backL(p) {
    const qr = p.qr && X().qrSvg ? X().qrSvg(X().qrUrl(p.qr)) : "";
    return `<div class="sfl l-bk ${p.peran ? "l-of" : ""}">
      <div class="l-bh"><h4>Scan aku, ya!</h4><p>di meja registrasi setiap hari pertandingan</p></div>
      <div class="l-qb">${qr}<div class="l-kd">${esc(p.kode || "-")}</div><div class="l-sm">Berlaku seluruh musim ${esc(p.season)}<br>Temukan kartu ini? Serahkan ke panitia</div></div>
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
  /* Saat mencetak: latar foto diganti otomatis dengan latar template kartu.
     Diproses di perangkat sekolah (MediaPipe, open source). Foto asli di database tidak diubah.
     Gagal (HP lama / tanpa internet) → foto asli dipakai apa adanya. */
  const MP = "https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@1.4.0";
  const MODEL = "https://storage.googleapis.com/mediapipe-models/image_segmenter/selfie_multiclass_256x256/float32/latest/selfie_multiclass_256x256.tflite";
  let segP = null;
  function segmenter() {
    if (!segP) segP = (async () => {
      const v = await import(MP + "/vision_bundle.mjs");
      const fs = await v.FilesetResolver.forVisionTasks(MP + "/wasm");
      return v.ImageSegmenter.createFromOptions(fs, { baseOptions: { modelAssetPath: MODEL, delegate: "CPU" }, runningMode: "IMAGE", outputCategoryMask: false, outputConfidenceMasks: true });
    })().catch((e) => { segP = null; throw e; });
    return segP;
  }
  async function potongLatar(url) {
    const seg = await segmenter();
    const im = new Image(); im.crossOrigin = "anonymous"; im.src = url; await im.decode();
    const k = Math.min(1, 720 / Math.max(im.naturalWidth, im.naturalHeight));
    const w = Math.round(im.naturalWidth * k), h = Math.round(im.naturalHeight * k);
    const c = document.createElement("canvas"); c.width = w; c.height = h;
    const g = c.getContext("2d", { willReadFrequently: true }); g.drawImage(im, 0, 0, w, h);
    const r = seg.segment(c), m = r.confidenceMasks[0], bg = m.getAsFloat32Array(), mw = m.width, mh = m.height;
    const d = g.getImageData(0, 0, w, h), px = d.data; let orang = 0;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const v = 1 - bg[Math.min(mh - 1, Math.floor(y * mh / h)) * mw + Math.min(mw - 1, Math.floor(x * mw / w))];
      const t = Math.max(0, Math.min(1, (v - 0.25) / 0.5)), a = t * t * (3 - 2 * t);
      px[(y * w + x) * 4 + 3] = Math.round(a * 255); orang += a;
    }
    r.confidenceMasks.forEach((x) => x.close());
    if (orang / (w * h) < 0.08) throw new Error("orang tidak terdeteksi");
    g.putImageData(d, 0, 0);
    return c.toDataURL("image/png");
  }
  async function rapikanFoto(items, info) {
    const ada = items.filter((p) => p.foto);
    if (!ada.length) return items;
    try { info && info("Menyiapkan perapi foto…"); await segmenter(); } catch (e) { console.warn("Perapi foto tidak tersedia", e); return items; }
    const out = [];
    for (const p of items) {
      if (!p.foto) { out.push(p); continue; }
      info && info(`Merapikan foto ${out.filter((x) => x.foto).length + 1}/${ada.length}…`);
      try { out.push({ ...p, foto: await potongLatar(p.foto), potong: true }); } catch (e) { console.warn("Foto dipakai apa adanya", e); out.push(p); }
    }
    return out;
  }
  async function print(items, wadah, judul, d) {
    css(); d = d || desain();
    if (d !== "potret") items = await rapikanFoto(items, X() && X().toast ? (t) => X().toast(t) : null);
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
