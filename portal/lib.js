/* SFL Portal — fungsi bersama untuk /portal dan /admin */
(function () {
  const CFG = window.SFL_PORTAL;
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];
  const esc = (v) => String(v ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

  const configured = () => !!(CFG.supabaseUrl && CFG.supabaseAnonKey && window.supabase);
  const sb = configured() ? window.supabase.createClient(CFG.supabaseUrl, CFG.supabaseAnonKey) : null;

  let toastTimer;
  function toast(msg, bad = false) {
    let t = $("#toast");
    if (!t) { t = document.createElement("div"); t.id = "toast"; t.className = "toast"; t.setAttribute("role", "status"); }
    // Saat kotak dialog terbuka, pesan harus ikut di dalamnya; kalau tidak, tertutup latar gelap dialog dan tak terlihat.
    const host = document.querySelector("dialog[open]") || document.body;
    if (t.parentNode !== host) host.appendChild(t);
    t.textContent = msg; t.classList.toggle("bad", bad); t.classList.add("show");
    clearTimeout(toastTimer); toastTimer = setTimeout(() => t.classList.remove("show"), bad ? 6000 : 3200);
  }

  // Pesan error Supabase → bahasa yang dimengerti sekolah
  function errMsg(e) {
    const m = (e && (e.message || e.error_description || e.msg)) || String(e || "");
    if (/Invalid login credentials/i.test(m)) return "Email atau password salah.";
    if (/Email not confirmed/i.test(m)) return "Email belum diverifikasi. Cek kotak masuk (atau folder spam) email kamu.";
    if (/already registered|already been registered/i.test(m)) return "Email ini sudah terdaftar. Silakan masuk, atau pakai Lupa password.";
    if (/Password should be at least/i.test(m)) return "Password minimal 8 karakter.";
    if (/rate limit|too many/i.test(m)) return "Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.";
    if (/row-level security/i.test(m)) return "Data ini sedang dikunci (sedang diverifikasi panitia) atau bukan milik akunmu.";
    if (/duplicate key.*teams_school_id_season_kategori/i.test(m)) return "Sekolahmu sudah mendaftarkan tim di kategori ini.";
    if (/players_team_nopunggung_uq/i.test(m)) return "Nomor punggung ini sudah dipakai pemain lain di tim yang sama.";
    if (/events_uq/i.test(m)) return "Kompetisi ini (kota & kategori yang sama) sudah dibuat.";
    if (/matches_event_id_kode_key/i.test(m)) return "Kode laga sudah dipakai di kompetisi ini.";
    if (/Payload too large|exceeded the maximum allowed size/i.test(m)) return "File terlalu besar (maks 5 MB).";
    if (/mime type/i.test(m)) return "Format file tidak didukung. Gunakan JPG, PNG, atau PDF.";
    if (/Failed to fetch|NetworkError/i.test(m)) return "Koneksi internet bermasalah. Coba lagi.";
    return m || "Terjadi kesalahan. Coba lagi.";
  }

  // Kecilkan foto sebelum diupload (hemat kuota & cepat di sinyal lemah). PDF dibiarkan.
  async function shrink(file, maxSide = 1600, quality = 0.82) {
    if (!file || !/^image\/(jpeg|png|webp)$/.test(file.type)) return file;
    try {
      const bmp = await createImageBitmap(file);
      const scale = Math.min(1, maxSide / Math.max(bmp.width, bmp.height));
      if (scale === 1 && file.size < 900000) return file;
      const c = document.createElement("canvas");
      c.width = Math.round(bmp.width * scale); c.height = Math.round(bmp.height * scale);
      c.getContext("2d").drawImage(bmp, 0, 0, c.width, c.height);
      const blob = await new Promise((r) => c.toBlob(r, "image/jpeg", quality));
      return blob && blob.size < file.size ? new File([blob], file.name.replace(/\.\w+$/, "") + ".jpg", { type: "image/jpeg" }) : file;
    } catch (e) { return file; }
  }

  function checkFile(file) {
    if (!file) return null;
    if (!/^(image\/(jpeg|png|webp)|application\/pdf)$/.test(file.type)) return "Format file harus JPG, PNG, atau PDF.";
    return null;
  }

  async function upload(path, file) {
    const f = await shrink(file);
    if (f.size > 5 * 1024 * 1024) throw new Error("File terlalu besar (maks 5 MB). Coba foto ulang dengan resolusi lebih kecil.");
    const { error } = await sb.storage.from("dokumen").upload(path, f, { upsert: true, contentType: f.type });
    if (error) throw error;
    return path;
  }

  const urlCache = new Map();
  async function signed(path) {
    if (!path) return null;
    const hit = urlCache.get(path);
    if (hit && hit.exp > Date.now()) return hit.url;
    const { data, error } = await sb.storage.from("dokumen").createSignedUrl(path, 600);
    if (error) return null;
    urlCache.set(path, { url: data.signedUrl, exp: Date.now() + 540000 });
    return data.signedUrl;
  }
  async function signedMany(paths) {
    const list = [...new Set(paths.filter(Boolean))].filter((p) => !(urlCache.get(p)?.exp > Date.now()));
    if (list.length) {
      const { data } = await sb.storage.from("dokumen").createSignedUrls(list, 600);
      (data || []).forEach((d) => d.signedUrl && urlCache.set(d.path, { url: d.signedUrl, exp: Date.now() + 540000 }));
    }
    return (p) => urlCache.get(p)?.url || null;
  }

  // Logo sekolah: bucket publik "logo". PNG transparan dipertahankan; diperkecil ke maks 800 px.
  const logoUrl = (path) => path ? `${CFG.supabaseUrl}/storage/v1/object/public/logo/${path.split("/").map(encodeURIComponent).join("/")}` : null;
  async function uploadLogo(schoolId, file) {
    if (!/^image\/(png|jpeg|webp)$/.test(file.type)) throw new Error("Logo harus berupa gambar PNG, JPG, atau WEBP.");
    let f = file;
    try {
      const bmp = await createImageBitmap(file), sc = Math.min(1, 800 / Math.max(bmp.width, bmp.height));
      if (sc < 1 || file.size > 1500000) {
        const c = document.createElement("canvas"); c.width = Math.round(bmp.width * sc); c.height = Math.round(bmp.height * sc);
        c.getContext("2d").drawImage(bmp, 0, 0, c.width, c.height);
        const type = file.type === "image/jpeg" ? "image/jpeg" : "image/png";
        const blob = await new Promise((r) => c.toBlob(r, type, 0.9));
        if (blob) f = new File([blob], "logo." + (type === "image/png" ? "png" : "jpg"), { type });
      }
    } catch (e) { /* pakai file asli */ }
    if (f.size > 2 * 1024 * 1024) throw new Error("Logo terlalu besar (maks 2 MB).");
    const path = `${schoolId}/logo-${Date.now().toString(36)}.${f.type === "image/jpeg" ? "jpg" : f.type === "image/webp" ? "webp" : "png"}`;
    const { error } = await sb.storage.from("logo").upload(path, f, { upsert: true, contentType: f.type });
    if (error) throw error;
    return path;
  }

  const fname = (file) => `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 7)}.${file.type === "application/pdf" ? "pdf" : "jpg"}`;
  const isPdf = (p) => /\.pdf$/i.test(p || "");

  // Cek umur sesuai kategori
  function ageIssue(tgl, kategori) {
    const k = CFG.kategori[kategori];
    if (!tgl || !k) return null;
    if (k.lahirMin && tgl < k.lahirMin) return `Lahir sebelum ${fmtDate(k.lahirMin)}, melebihi batas umur ${kategori}`;
    if (k.lahirMax && tgl > k.lahirMax) return `Lahir setelah ${fmtDate(k.lahirMax)}, di bawah batas umur ${kategori}`;
    return null;
  }
  const fmtDate = (d) => d ? new Date(d + (d.length === 10 ? "T00:00:00" : "")).toLocaleDateString("id-ID", { day: "numeric", month: "short", year: "numeric" }) : "-";
  // Teks pengumuman: aman (di-escape), baris baru → <br>, tautan https jadi link.
  const teks = (t) => esc(t || "").replace(/(https?:\/\/[^\s<]+?)(?=&quot;|&#39;|[.,;:!?)\]]*(?:\s|<|$))/g, '<a href="$1" target="_blank" rel="noopener">$1</a>').replace(/\n/g, "<br>");
  // Tombol dokumen: ikon + nama berkas. href kosong = belum diunggah.
  const IC_IMG = '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="4" width="18" height="16" rx="3"/><circle cx="9" cy="10" r="2"/><path d="m21 16-5-5-8 8"/></svg>';
  const IC_DOC = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5M9 13h6M9 17h4"/></svg>';
  const docChip = (label, href, img) => {
    const ic = (img ?? /foto|logo/i.test(label)) ? IC_IMG : IC_DOC;
    return href ? `<a class="doc" href="${esc(href)}" target="_blank" rel="noopener" title="Buka ${esc(label)}"><i>${ic}</i><span>${esc(label)}</span><em aria-hidden="true">↗</em></a>`
      : `<span class="doc miss" title="${esc(label)} belum diunggah"><i>${ic}</i><span>${esc(label)}</span><em>belum ada</em></span>`;
  };
  const fmtWaktu = (d) => d ? new Date(d).toLocaleString("id-ID", { day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" }).replace(/\./g, ":") : "-";
  const umur = (d) => { if (!d) return ""; const b = new Date(d + "T00:00:00"), n = new Date(); let a = n.getFullYear() - b.getFullYear(); if (n < new Date(n.getFullYear(), b.getMonth(), b.getDate())) a--; return a; };

  const TEAM_STATUS = {
    draft: ["Draft", ""], diajukan: ["Menunggu verifikasi", "info"],
    perlu_perbaikan: ["Perlu perbaikan", "bad"], disetujui: ["Disetujui", "ok"]
  };
  const PAY_STATUS = {
    belum: ["Belum bayar", ""], menunggu_cek: ["Bukti dicek panitia", "info"],
    lunas: ["Lunas", "ok"], ditolak: ["Bukti ditolak", "bad"]
  };
  const PLAYER_STATUS = { menunggu: ["Menunggu", ""], disetujui: ["Disetujui", "ok"], ditolak: ["Ditolak", "bad"] };
  const badge = (map, s) => { const [t, c] = map[s] || [s, ""]; return `<span class="badge ${c}">${esc(t)}</span>`; };

  // Peran official tim. Batas jumlah per tim ada di config.js (officials).
  const PERAN = { pelatih: "Pelatih", asisten_pelatih: "Asisten pelatih" };
  // Isi QR di ID card: link verifikasi (hanya panitia yang login bisa melihat datanya).
  const qrUrl = (token) => `https://sfliga.com/cek/#${token}`;
  function qrSvg(text, cls = "") {
    if (!window.qrcode) return "";
    const q = window.qrcode(0, "M"); q.addData(text); q.make();
    const n = q.getModuleCount(); let d = "";
    for (let r = 0; r < n; r++) for (let c = 0; c < n; c++) if (q.isDark(r, c)) d += `M${c} ${r}h1v1h-1z`;
    return `<svg class="${cls}" viewBox="-2 -2 ${n + 4} ${n + 4}" shape-rendering="crispEdges" aria-label="QR"><rect x="-2" y="-2" width="${n + 4}" height="${n + 4}" fill="#fff"/><path d="${d}" fill="#0b2547"/></svg>`;
  }

  function waLink(text) {
    return CFG.waPanitia ? `https://wa.me/${CFG.waPanitia}?text=${encodeURIComponent(text)}` : null;
  }

  function notConfigured(el) {
    el.innerHTML = `<div class="card auth"><h2>Portal belum aktif</h2>
      <p class="muted">Portal SFL sedang disiapkan. Pendaftaran online akan dibuka bersama pengumuman resmi SFL ${CFG.season}.</p>
      <a class="btn gold" href="/">Kembali ke sfliga.com</a></div>`;
  }

  window.SFLX = { CFG, $, $$, esc, sb, configured, toast, errMsg, upload, signed, signedMany, fname, isPdf, checkFile,
    ageIssue, fmtDate, umur, logoUrl, uploadLogo, TEAM_STATUS, PAY_STATUS, PLAYER_STATUS, badge, waLink, notConfigured, PERAN, qrUrl, qrSvg, teks, fmtWaktu, docChip };
})();
