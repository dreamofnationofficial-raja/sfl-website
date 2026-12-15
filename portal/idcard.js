/* ID card SFL fisik: depan + belakang, ukuran kartu standar 54 × 85,6 mm (potret, untuk lanyard).
   Dipakai panel admin (cetak semua) dan akun tim (sekolah mengunduh/mencetak kartunya sendiri).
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

  function front(p) {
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
        ${p.event ? `<div class="c-ch"><span>${esc(p.event)}</span></div>` : ""}</div>
      <div class="c-ft"><span>ID</span><b>${esc(p.kode || "-")}</b><span>${of ? "OFFICIAL" : "PLAYER"}</span></div></div>`;
  }
  function back(p) {
    const qr = p.qr && X().qrSvg ? X().qrSvg(X().qrUrl(p.qr)) : "";
    return `<div class="sfc c-bk ${p.peran ? "c-of" : ""}">${FIELD}
      <div class="c-hd">SFL ${esc(p.season)}</div><div class="c-sub">KARTU IDENTITAS ${p.peran ? "OFFICIAL" : "PEMAIN"}</div>
      <div class="c-qb">${qr}</div>
      <div class="c-kd">${esc(p.kode || "-")}</div>
      <p class="c-ins">Tunjukkan & <b>scan di meja registrasi</b> setiap hari pertandingan.</p>
      <ul class="c-ul"><li>Hanya berlaku untuk pemilik kartu; foto dicocokkan panitia.</li><li>Berlaku musim ${esc(p.season)} untuk event yang diikuti tim.</li><li>Bila menemukan kartu ini, serahkan ke panitia SFL.</li></ul>
      <div class="c-mas"><img src="/img/maskot/tetes-sapa.webp" alt=""><img src="/img/maskot/monster-sapa.webp" alt=""></div>
      <div class="c-ft"><span>sfliga.com</span><span>@sfleaguee</span></div></div>`;
  }
  async function print(items, wadah, judul) {
    css();
    let root = wadah;
    if (!root) { root = document.getElementById("sfc-print") || Object.assign(document.createElement("div"), { id: "sfc-print" }); document.body.append(root); }
    root.classList.add("sfc-root"); root.style.display = "none";
    const pages = [];
    for (let i = 0; i < items.length; i += 9) {
      const g = items.slice(i, i + 9), n = Math.ceil(g.length / 3) * 3;
      const pad = [...g, ...Array(n - g.length).fill(null)];
      // belakang: tiap baris dibalik kiri-kanan supaya pas saat kertas dibalik di sisi panjang
      const rows = []; for (let r = 0; r < n; r += 3) rows.push(pad.slice(r, r + 3).reverse());
      const hal = Math.floor(i / 9) + 1;
      pages.push(`<section class="sfc-sheet"><p class="sfc-cap">${esc(judul || "ID card SFL")} · lembar ${hal} · DEPAN</p><div class="sfc-page">${g.map(front).join("")}</div></section>`);
      pages.push(`<section class="sfc-sheet"><p class="sfc-cap">Lembar ${hal} · BELAKANG (cetak bolak-balik, balik di sisi panjang)</p><div class="sfc-page">${rows.flat().map((p) => p ? back(p) : `<div class="sfc sfc-gap"></div>`).join("")}</div></section>`);
    }
    root.innerHTML = pages.join("");
    const imgs = [...root.querySelectorAll("img")];
    await Promise.all(imgs.map((im) => im.complete ? 0 : new Promise((r) => { im.onload = im.onerror = r; })));
    if (document.fonts && document.fonts.ready) await document.fonts.ready;
    window.print();
  }
  window.SFLCARD = { css, front, back, print };
})();
