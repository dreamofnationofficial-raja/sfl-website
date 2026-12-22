/* Sistem gerak SFL — dipakai Akun Tim, Panel Admin, LO, FAQ, beranda.
   Aturan: easing ease-out (tidak linear) · stagger 50 ms per item · press scale 0.96 + spring balik
   · durasi 200–300 ms · dialog/menu muncul dari tombol yang di-tap.
   Opsi lewat atribut script: data-mv="press,dialog" (default: press,dialog,stagger).
   Mati otomatis bila perangkat memakai "kurangi gerakan". */
(function () {
  "use strict";
  if (window.MV) return;
  var reduce = window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches;
  var EASE = "cubic-bezier(.22,1,.36,1)";          // ease-out
  var D = { fast: 200, base: 250, slow: 300 };
  var STEP = 50, CAP = 8;                           // stagger 50 ms, maks 8 langkah
  var me = document.currentScript;
  var opt = ((me && me.getAttribute("data-mv")) || "press,dialog,stagger").split(",").map(function (s) { return s.trim(); });
  var on = function (k) { return !reduce && opt.indexOf(k) >= 0; };
  var can = !!(Element.prototype.animate);

  /* token CSS + latar dialog */
  var css = ":root{--mv-ease:" + EASE + ";--mv-fast:200ms;--mv-base:250ms;--mv-slow:300ms}" +
    (reduce ? "" : "dialog[open]::backdrop{animation:mvFade 200ms " + EASE + "}@keyframes mvFade{from{opacity:0}}");
  var st = document.createElement("style"); st.textContent = css; (document.head || document.documentElement).appendChild(st);

  /* titik tap terakhir (untuk origin) */
  var tap = { x: 0, y: 0, t: 0, el: null };
  document.addEventListener("pointerdown", function (e) { tap = { x: e.clientX, y: e.clientY, t: Date.now(), el: e.target }; }, true);

  function originFrom(el, point) {
    var r = el.getBoundingClientRect();
    var p = point || (Date.now() - tap.t < 1500 ? tap : null);
    if (!p) return "50% 50%";
    return Math.round(p.x - r.left) + "px " + Math.round(p.y - r.top) + "px";
  }
  function centerOf(btn) { var r = btn.getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2 }; }

  /* muncul dari tombol: dialog & menu */
  function popFrom(el, btnOrPoint) {
    if (reduce || !can || !el) return;
    var p = btnOrPoint && btnOrPoint.getBoundingClientRect ? centerOf(btnOrPoint) : btnOrPoint;
    el.style.transformOrigin = originFrom(el, p);
    el.animate([{ opacity: 0, scale: ".9" }, { opacity: 1, scale: "1" }], { duration: D.base, easing: EASE });
  }

  /* stagger daftar */
  function reveal(items, start) {
    if (reduce || !can) return;
    var n = 0;
    for (var i = 0; i < items.length; i++) {
      var it = items[i];
      it.animate([{ opacity: 0, translate: "0 8px" }, { opacity: 1, translate: "0 0" }],
        { duration: D.base, easing: EASE, delay: (start || 0) + Math.min(n, CAP) * STEP, fill: "backwards" });
      n++;
    }
  }

  /* ---------- press: scale 0.96 lalu spring balik ---------- */
  var PRESS = "button,.btn,[role=button],summary,.tabs button,a.chip,.idv-card,[data-press]";
  if (on("press") && can) {
    var cur = null;
    var down = function (e) {
      if (e.button !== 0) return;
      var el = e.target.closest && e.target.closest(PRESS);
      if (!el || el.disabled || el.getAttribute("aria-disabled") === "true") return;
      cur = el;
      el.animate([{ scale: "1" }, { scale: ".96" }], { duration: 120, easing: EASE, fill: "forwards", id: "mvdown" });
    };
    var upf = function () {
      if (!cur) return; var el = cur; cur = null;
      el.getAnimations().forEach(function (a) { if (a.id === "mvdown") a.cancel(); });
      el.animate([{ scale: ".96" }, { scale: "1.02", offset: .45 }, { scale: ".995", offset: .75 }, { scale: "1" }],
        { duration: D.slow, easing: EASE });
    };
    document.addEventListener("pointerdown", down, true);
    ["pointerup", "pointercancel", "dragstart"].forEach(function (t) { document.addEventListener(t, upf, true); });
    window.addEventListener("blur", upf);
  }

  /* ---------- dialog: muncul dari titik tap ---------- */
  if (on("dialog") && can && window.MutationObserver) {
    new MutationObserver(function (ms) {
      ms.forEach(function (m) {
        var d = m.target;
        if (d.tagName === "DIALOG" && d.open && m.oldValue === null) popFrom(d);
      });
    }).observe(document.documentElement, { attributes: true, attributeFilter: ["open"], attributeOldValue: true, subtree: true });
  }

  /* ---------- stagger: item daftar yang baru dirender ---------- */
  var SKIP = /^(SCRIPT|STYLE|OPTION|OPTGROUP|BR|HR|LINK|META|TEMPLATE|SVG|PATH|G|CANVAS|VIDEO|SOURCE|INPUT|LABEL|SPAN|B|I|EM|STRONG|SMALL|SUP|SUB|CODE|IMG|TH|TD|THEAD)$/;
  var seen = new Map();                       // kunci item → waktu tampil (hindari animasi ulang saat data dimuat ulang)
  function keyOf(el) {
    var host = el.parentElement && el.parentElement.closest("[id]");
    return (host ? host.id : "") + "|" + el.tagName + "|" + (el.textContent || "").replace(/\s+/g, " ").trim().slice(0, 90);
  }
  function fresh(el) {
    var k = keyOf(el), now = Date.now(), t = seen.get(k);
    seen.set(k, now);
    return !(t && now - t < 60000);
  }
  function sig(el) { return el.tagName + "." + (typeof el.className === "string" ? el.className.split(" ")[0] : ""); }
  function visible(el) { return el.offsetParent !== null || getComputedStyle(el).position === "fixed"; }
  function listsIn(root, out) {
    // cari kontainer dengan ≥3 anak yang seragam (baris tabel, kartu, item)
    var stack = [root], guard = 0;
    while (stack.length && guard++ < 600) {
      var n = stack.pop();
      if (n.hasAttribute && n.hasAttribute("data-mv-off")) continue;
      var kids = n.children; if (!kids || !kids.length) continue;
      if (kids.length >= 3 && !SKIP.test(n.tagName) && n.tagName !== "SELECT") {
        var s0 = sig(kids[0]), same = 0;
        for (var i = 0; i < kids.length; i++) if (sig(kids[i]) === s0) same++;
        if (same / kids.length >= .8 && !SKIP.test(kids[0].tagName)) { out.push(Array.prototype.slice.call(kids)); continue; }
      }
      for (var j = kids.length - 1; j >= 0; j--) stack.push(kids[j]);
    }
  }
  if (on("stagger") && can && window.MutationObserver) {
    var pending = [], raf = 0;
    var flush = function () {
      raf = 0;
      var batch = pending; pending = [];
      var groups = [], done = new Set();
      batch.forEach(function (rec) {
        var els = rec.filter(function (e) { return e.isConnected && !SKIP.test(e.tagName) && !e.closest("dialog:not([open]),svg,select,[data-mv-off]"); });
        // hanya item daftar yang seragam (baris, kartu, item) yang dibuat berurutan
        var s0 = els.length ? sig(els[0]) : "", uni = els.length >= 3 && els.every(function (e) { return sig(e) === s0; });
        if (uni) groups.push(els); else els.forEach(function (e) { listsIn(e, groups); });
      });
      groups.forEach(function (g) {
        var items = g.filter(function (e) {
          if (done.has(e)) return false;
          for (var p = e.parentElement; p; p = p.parentElement) if (done.has(p)) return false;
          return visible(e) && fresh(e);
        });
        items.forEach(function (e) { done.add(e); });
        if (items.length) reveal(items);
      });
    };
    new MutationObserver(function (ms) {
      var byParent = new Map();
      ms.forEach(function (m) {
        if (!m.addedNodes.length) return;
        var arr = byParent.get(m.target) || [];
        m.addedNodes.forEach(function (n) { if (n.nodeType === 1) arr.push(n); });
        if (arr.length) byParent.set(m.target, arr);
      });
      byParent.forEach(function (arr) { pending.push(arr); });
      if (pending.length && !raf) raf = requestAnimationFrame(flush);
    }).observe(document.documentElement, { childList: true, subtree: true });
  }

  window.MV = { EASE: EASE, D: D, popFrom: popFrom, reveal: reveal, reduce: reduce };
})();
