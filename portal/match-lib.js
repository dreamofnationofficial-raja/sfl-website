/* SFL — logika pertandingan bersama (panel admin & sfliga.com).
   Klasemen, pembagian grup, jadwal otomatis, dan bagan gugur. Tidak menyentuh database. */
(function (root) {
  const LETTERS = "ABCDEFGH";
  const GROUP_RANK_LABEL = (r) => (r === 1 ? "Juara" : r === 2 ? "Runner-up" : `Peringkat ${r}`);

  /* ---------- Babak gugur ---------- */
  const BABAK = { 16: ["16 Besar", "R16-"], 8: ["Perempat final", "PF"], 4: ["Semifinal", "SF"], 2: ["Final", "F"] };
  const teamsInRound = (K, ronde) => K / 2 ** (ronde - 1);
  const babakNama = (K, ronde) => (BABAK[teamsInRound(K, ronde)] || ["Babak " + ronde])[0];
  const babakKode = (K, ronde, pos) => { const t = teamsInRound(K, ronde); return t === 2 ? "F" : (BABAK[t] ? BABAK[t][1] : "R" + ronde + "-") + pos; };
  const rondeCount = (K) => (K >= 2 ? Math.round(Math.log2(K)) : 0);

  // Posisi unggulan standar: 1 dan 2 baru bisa bertemu di final.
  function bracketOrder(K) {
    let o = [1, 2];
    while (o.length < K) { const n = o.length * 2; o = o.flatMap((s) => [s, n + 1 - s]); }
    return o.slice(0, K);
  }

  /* ---------- Format ---------- */
  function groupSizes(n, G) {
    if (!G) return [];
    const base = Math.floor(n / G), extra = n % G;
    return Array.from({ length: G }, (_, i) => base + (i < extra ? 1 : 0));
  }
  function suggestFormat(n) {
    if (n < 4) return { grup: 1, gugur: 0 };
    if (n <= 5) return { grup: 1, gugur: 2 };
    const G = Math.max(2, Math.min(8, Math.round(n / 4)));
    return { grup: G, gugur: G <= 3 ? 4 : G <= 8 && n >= 8 ? 8 : 4 };
  }
  // Ringkasan + validasi format: jumlah laga, laga per tim, siapa yang lolos.
  function formatInfo(n, G, K) {
    const err = [];
    if (G === 0 && K === 0) err.push("Pilih minimal fase grup atau babak gugur.");
    if (K > n) err.push(`Babak gugur ${K} tim butuh minimal ${K} tim.`);
    if (G === 0 && K && n !== K) err.push(`Tanpa fase grup, jumlah tim harus tepat ${K}.`);
    const sizes = groupSizes(n, G);
    if (G && Math.min(...sizes) < 2) err.push("Setiap grup minimal 2 tim.");
    let q = 0, r = 0;
    if (G && K) {
      q = Math.floor(K / G); r = K - q * G;
      if (q < 1) err.push(`Babak gugur ${K} tim terlalu kecil untuk ${G} grup.`);
      if (Math.min(...sizes) < q + (r ? 1 : 0)) err.push("Grup terlalu kecil untuk jumlah tim yang lolos.");
    }
    const grupLaga = sizes.reduce((a, s) => a + (s * (s - 1)) / 2, 0);
    const gugurLaga = K ? K - 1 : 0;
    const lolos = !G ? (K ? "Semua tim langsung babak gugur" : "")
      : !K ? "Klasemen akhir menentukan juara"
      : [q ? `${q === 1 ? "Juara" : `${q} teratas`} tiap grup` : "", r ? `${r} ${GROUP_RANK_LABEL(q + 1).toLowerCase()} terbaik` : ""].filter(Boolean).join(" + ");
    return { sizes, q, r, grupLaga, gugurLaga, total: grupLaga + gugurLaga,
      lagaPerTim: sizes.length ? [Math.min(...sizes) - 1, Math.max(...sizes) - 1] : [0, 0], lolos, err };
  }

  /* ---------- Undian grup ---------- */
  function drawGroups(teamIds, G, rnd = Math.random) {
    const a = [...teamIds];
    for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
    const sizes = groupSizes(a.length, G), out = {};
    let k = 0; sizes.forEach((s, g) => { for (let i = 0; i < s; i++) out[a[k++]] = LETTERS[g]; });
    return out;
  }

  // Round robin (metode lingkaran): array putaran, tiap putaran berisi pasangan [home, away]
  function roundRobin(ids) {
    const t = [...ids]; if (t.length % 2) t.push(null);
    const n = t.length, rounds = [];
    for (let r = 0; r < n - 1; r++) {
      const pr = [];
      for (let i = 0; i < n / 2; i++) {
        const a = t[i], b = t[n - 1 - i];
        if (a && b) pr.push(r % 2 ? [b, a] : [a, b]);
      }
      rounds.push(pr);
      t.splice(1, 0, t.pop());
    }
    return rounds;
  }

  // Slot unggulan babak gugur dari fase grup: [{rank, grup}] atau [{rank, best:i}]
  function seedSlots(G, K) {
    if (!G) return Array.from({ length: K }, (_, i) => ({ seed: i + 1 }));
    const q = Math.floor(K / G), r = K - q * G, out = [];
    for (let rank = 1; rank <= q; rank++) for (let g = 0; g < G; g++) out.push({ rank, grup: LETTERS[g] });
    for (let i = 1; i <= r; i++) out.push({ rank: q + 1, best: i });
    return out;
  }
  const slotLabel = (s, r) => s.seed ? `Unggulan ${s.seed}` : s.best ? `${GROUP_RANK_LABEL(s.rank)} terbaik${r > 1 ? " " + s.best : ""}` : `${GROUP_RANK_LABEL(s.rank)} Grup ${s.grup}`;

  // Pasangan babak pertama; tukar lawan bila dua tim dari grup yang sama bertemu.
  function pairFirstRound(seeds) {
    const K = seeds.length, ord = bracketOrder(K);
    const pairs = []; for (let i = 0; i < K; i += 2) pairs.push([seeds[ord[i] - 1], seeds[ord[i + 1] - 1]]);
    const clash = (a, b) => a && b && a.grup && b.grup && a.grup === b.grup;
    for (let i = 0; i < pairs.length; i++) {
      if (!clash(pairs[i][0], pairs[i][1])) continue;
      // cari pasangan lain terdekat yang bisa ditukar lawannya tanpa bentrok
      const cand = pairs.map((_, j) => j).filter((j) => j !== i).sort((x, y) => Math.abs(x - i) - Math.abs(y - i));
      for (const j of cand) {
        if (!clash(pairs[i][0], pairs[j][1]) && !clash(pairs[j][0], pairs[i][1])) {
          [pairs[i][1], pairs[j][1]] = [pairs[j][1], pairs[i][1]]; break;
        }
      }
    }
    return pairs;
  }

  /* ---------- Membuat semua laga ---------- */
  const uid = () => (root.crypto && root.crypto.randomUUID ? root.crypto.randomUUID()
    : "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, (c) => { const r = (Math.random() * 16) | 0; return (c === "x" ? r : (r & 3) | 8).toString(16); }));

  // ev: {id, jumlah_grup, ukuran_gugur}; ets: [{team_id, grup}]
  function buildMatches(ev, ets) {
    const G = ev.jumlah_grup, K = ev.ukuran_gugur, out = [];
    // fase grup: putaran diselang-seling antargrup supaya tim punya jeda
    if (G) {
      const per = LETTERS.slice(0, G).split("").map((g) => ({ g, rounds: roundRobin(ets.filter((t) => t.grup === g).map((t) => t.team_id)) }));
      const maxR = Math.max(...per.map((p) => p.rounds.length));
      const cnt = {};
      for (let r = 0; r < maxR; r++) per.forEach(({ g, rounds }) => (rounds[r] || []).forEach(([h, a]) => {
        cnt[g] = (cnt[g] || 0) + 1;
        out.push({ id: uid(), event_id: ev.id, kode: g + cnt[g], fase: "grup", grup: g, ronde: r + 1, posisi: cnt[g], hari: 1, home_team_id: h, away_team_id: a });
      }));
    }
    if (K >= 2) {
      const R = rondeCount(K), hari = G && ev.hari_gugur !== 1 ? 2 : 1, rounds = [];
      for (let r = 1; r <= R; r++) {
        const n = teamsInRound(K, r) / 2;
        rounds.push(Array.from({ length: n }, (_, i) => ({ id: uid(), event_id: ev.id, kode: babakKode(K, r, i + 1), fase: "gugur", ronde: r, posisi: i + 1, hari })));
      }
      // label babak pertama
      const slots = seedSlots(G, K), r1 = pairFirstRound(slots), q = G ? Math.floor(K / G) : 0, rr = G ? K - q * G : 0;
      rounds[0].forEach((m, i) => { m.home_label = slotLabel(r1[i][0], rr); m.away_label = slotLabel(r1[i][1], rr); });
      for (let r = 1; r < R; r++) rounds[r].forEach((m, i) => {
        const a = rounds[r - 1][2 * i], b = rounds[r - 1][2 * i + 1];
        a.next_match_id = m.id; a.next_slot = "home"; b.next_match_id = m.id; b.next_slot = "away";
        m.home_label = "Pemenang " + a.kode; m.away_label = "Pemenang " + b.kode;
      });
      rounds.flat().forEach((m) => out.push(m));
    }
    out.forEach((m, i) => (m.no_laga = i + 1));
    return out;
  }

  /* ---------- Jadwal otomatis ---------- */
  const toMin = (t) => { if (!t) return null; const [h, m] = String(t).split(":").map(Number); return h * 60 + (m || 0); };
  const toTime = (min) => `${String(Math.floor(min / 60) % 24).padStart(2, "0")}:${String(min % 60).padStart(2, "0")}`;
  // set: {jam1, jam2, durasi (menit per slot termasuk jeda), lapangan (jumlah), lapMulai (nomor lapangan pertama)}
  function autoSchedule(matches, set) {
    const L = Math.max(1, +set.lapangan || 1), D = Math.max(5, +set.durasi || 20), L0 = Math.max(1, +set.lapMulai || 1), upd = [];
    [1, 2, 3].forEach((hari) => {
      const q = matches.filter((m) => m.hari === hari).sort((a, b) => (a.fase === "gugur") - (b.fase === "gugur") || a.ronde - b.ronde || a.no_laga - b.no_laga);
      if (!q.length) return;
      let t = toMin(hari === 1 ? set.jam1 : set.jam2 || set.jam1) ?? 480, prev = new Set(), doneRonde = {};
      const left = [...q];
      while (left.length) {
        const slot = [], busy = new Set();
        const ok = (m, strict) => {
          const ts = [m.home_team_id, m.away_team_id].filter(Boolean);
          if (ts.some((x) => busy.has(x))) return false;
          if (strict && ts.some((x) => prev.has(x))) return false;
          // babak gugur: babak sebelumnya harus sudah dijadwalkan di slot lebih awal
          if (m.fase === "gugur" && m.ronde > 1 && (doneRonde[m.ronde - 1] || 0) < q.filter((x) => x.fase === "gugur" && x.ronde === m.ronde - 1).length) return false;
          if (m.fase === "gugur" && q.some((x) => x.fase === "grup" && left.includes(x))) return false;
          return true;
        };
        for (const strict of [true, false]) for (const m of [...left]) {
          if (slot.length >= L) break;
          if (ok(m, strict)) { slot.push(m); left.splice(left.indexOf(m), 1); [m.home_team_id, m.away_team_id].forEach((x) => x && busy.add(x)); }
        }
        if (!slot.length) { slot.push(left.shift()); }
        slot.forEach((m, i) => upd.push({ id: m.id, jam: toTime(t), lapangan: String(L0 + i) }));
        slot.forEach((m) => { if (m.fase === "gugur") doneRonde[m.ronde] = (doneRonde[m.ronde] || 0) + 1; });
        prev = busy; t += D;
      }
    });
    return upd;
  }

  /* ---------- Hasil laga ---------- */
  function winner(m) {
    if (m.status !== "selesai" || !m.home_team_id || !m.away_team_id) return null;
    if (m.fase !== "penentu" && m.skor_home !== m.skor_away) return m.skor_home > m.skor_away ? m.home_team_id : m.away_team_id;
    return m.glad_pemenang || null;
  }
  const isGladiator = (m) => !!m.glad_pemenang && (m.fase === "penentu" || m.skor_home === m.skor_away);
  const fmtDetik = (s) => (s == null ? "" : `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`);
  const parseDetik = (v) => { const m = String(v || "").trim().match(/^(\d{1,2})(?:[:.,](\d{1,2}))?$/); if (!m) return null; const s = m[2] == null ? +m[1] * 60 : +m[1] * 60 + +m[2]; return s <= 180 ? s : null; };
  const faseDariDetik = (s) => (s == null ? null : s < 60 ? "3v3" : s < 120 ? "2v2" : "1v1");
  const gladText = (m) => !isGladiator(m) ? "" : m.glad_fase === "penalti" ? `Penalti sudden death ${m.pen_home}–${m.pen_away}` : `Gladiator ${m.glad_fase}${m.glad_detik != null ? ` · ${fmtDetik(m.glad_detik)}` : ""}`;

  /* ---------- Klasemen ---------- */
  // ets: [{team_id, grup, peringkat_manual, nama}]; matches: semua laga event
  function standings(ev, ets, matches) {
    const G = ev.jumlah_grup, K = ev.ukuran_gugur;
    const q = G && K ? Math.floor(K / G) : 0, r = G && K ? K - q * G : 0;
    const relevantMax = !K ? 2 : q + (r ? 1 : 0);   // peringkat yang memengaruhi kelolosan / unggulan
    const groups = [];
    for (let gi = 0; gi < G; gi++) {
      const g = LETTERS[gi];
      const teams = ets.filter((t) => t.grup === g);
      const gm = matches.filter((m) => m.fase === "grup" && m.grup === g);
      const done = gm.filter((m) => m.status === "selesai");
      const pen = matches.filter((m) => m.fase === "penentu" && m.grup === g);
      const row = {};
      teams.forEach((t) => (row[t.team_id] = { team_id: t.team_id, nama: t.nama, manual: t.peringkat_manual, main: 0, m: 0, s: 0, k: 0, gm: 0, gk: 0, sg: 0, poin: 0, ket: "" }));
      done.forEach((m) => {
        const h = row[m.home_team_id], a = row[m.away_team_id]; if (!h || !a) return;
        h.main++; a.main++; h.gm += m.skor_home; h.gk += m.skor_away; a.gm += m.skor_away; a.gk += m.skor_home;
        if (m.skor_home > m.skor_away) { h.m++; a.k++; h.poin += 3; } else if (m.skor_home < m.skor_away) { a.m++; h.k++; a.poin += 3; } else { h.s++; a.s++; h.poin++; a.poin++; }
      });
      Object.values(row).forEach((x) => (x.sg = x.gm - x.gk));
      const complete = gm.length > 0 && done.length === gm.length;
      const needs = [];   // {teams:[ids], missing:[[a,b]]}

      const partition = (set, key) => {
        const sorted = [...set].sort((a, b) => key(b) - key(a)), parts = [];
        sorted.forEach((x) => { const last = parts[parts.length - 1]; if (last && key(last[0]) === key(x)) last.push(x); else parts.push([x]); });
        return parts;
      };
      const h2hPts = (set) => {
        const ids = new Set(set.map((x) => x.team_id)), p = {};
        set.forEach((x) => (p[x.team_id] = 0));
        done.forEach((m) => { if (!ids.has(m.home_team_id) || !ids.has(m.away_team_id)) return;
          if (m.skor_home > m.skor_away) p[m.home_team_id] += 3; else if (m.skor_home < m.skor_away) p[m.away_team_id] += 3; else { p[m.home_team_id]++; p[m.away_team_id]++; } });
        return p;
      };
      let pos = 0; const ordered = [];
      const resolve = (set, level, startPos) => {
        if (set.length === 1) { ordered.push(set[0]); return; }
        const relevant = complete && startPos <= relevantMax;
        if (level === "h2h") {
          const p = h2hPts(set), parts = partition(set, (x) => p[x.team_id]);
          if (parts.length > 1) { let sp = startPos; parts.forEach((pt) => { pt.forEach((x) => pt.length === 1 && (x.ket = x.ket || "Head-to-head")); resolve(pt, "h2h", sp); sp += pt.length; }); return; }
          return resolve(set, "sg", startPos);
        }
        if (level === "sg" || level === "gm") {
          const key = level === "sg" ? (x) => x.sg : (x) => x.gm, parts = partition(set, key);
          let sp = startPos;
          parts.forEach((pt) => { if (pt.length === 1) { if (parts.length > 1) pt[0].ket = pt[0].ket || (level === "sg" ? "Selisih gol" : "Jumlah gol"); ordered.push(pt[0]); } else resolve(pt, level === "sg" ? "gm" : "glad", sp); sp += pt.length; });
          return;
        }
        if (level === "glad") {
          const ids = new Set(set.map((x) => x.team_id)), wins = {}, played = new Set();
          set.forEach((x) => (wins[x.team_id] = 0));
          pen.forEach((m) => { if (!ids.has(m.home_team_id) || !ids.has(m.away_team_id)) return;
            const w = winner(m); if (w) { wins[w]++; played.add([m.home_team_id, m.away_team_id].sort().join("|")); } });
          const missing = [];
          for (let i = 0; i < set.length; i++) for (let j = i + 1; j < set.length; j++) {
            const k = [set[i].team_id, set[j].team_id].sort().join("|"); if (!played.has(k)) missing.push([set[i].team_id, set[j].team_id]); }
          if (relevant && missing.length) needs.push({ teams: set.map((x) => x.team_id), missing });
          const parts = played.size ? partition(set, (x) => wins[x.team_id]) : [set];
          let sp = startPos;
          parts.forEach((pt) => { if (pt.length === 1) { if (parts.length > 1) pt[0].ket = "Gladiator"; ordered.push(pt[0]); } else resolve(pt, "manual", sp); sp += pt.length; });
          return;
        }
        // manual: peringkat_manual dari panitia, lalu nama (sementara)
        const s = [...set].sort((a, b) => (a.manual ?? 99) - (b.manual ?? 99) || String(a.nama).localeCompare(String(b.nama)));
        s.forEach((x) => { if (x.manual != null && complete) x.ket = "Ditetapkan panitia"; ordered.push(x); });
      };
      const byPts = partition(Object.values(row), (x) => x.poin);
      byPts.forEach((pt) => { resolve(pt, "h2h", pos + 1); pos += pt.length; });
      ordered.forEach((x, i) => (x.rank = i + 1));
      groups.push({ grup: g, rows: ordered, complete, matches: gm.length, played: done.length, needs, penentu: pen });
    }
    return { groups, q, r, relevantMax };
  }

  // Tim lolos & pasangan babak pertama gugur. Hasil: {ready, problems, pairs:[[teamA, teamB]]}
  function knockoutFill(ev, st) {
    const G = ev.jumlah_grup, K = ev.ukuran_gugur, problems = [];
    if (!G || !K) return { ready: false, problems: ["Format ini tidak mengisi bagan dari klasemen."], pairs: [] };
    st.groups.forEach((g) => {
      if (!g.complete) problems.push(`Grup ${g.grup}: ${g.played}/${g.matches} laga selesai.`);
      g.needs.forEach((n) => problems.push(`Grup ${g.grup}: butuh Gladiator penentu (${n.missing.length} laga).`));
    });
    const { q, r } = st, seeds = [];
    for (let rank = 1; rank <= q; rank++) st.groups.forEach((g) => { const x = g.rows[rank - 1]; seeds.push(x ? { team_id: x.team_id, nama: x.nama, grup: g.grup, rank } : null); });
    let bestWarn = "";
    if (r) {
      const cands = st.groups.map((g) => g.rows[q]).filter(Boolean).map((x) => ({ ...x, grup: st.groups.find((g) => g.rows.includes(x)).grup }));
      const per = (x, k) => (x.main ? x[k] / x.main : 0);
      cands.sort((a, b) => per(b, "poin") - per(a, "poin") || per(b, "sg") - per(a, "sg") || per(b, "gm") - per(a, "gm") || String(a.nama).localeCompare(String(b.nama)));
      const cut = cands[r - 1], nxt = cands[r];
      if (cut && nxt && per(cut, "poin") === per(nxt, "poin") && per(cut, "sg") === per(nxt, "sg") && per(cut, "gm") === per(nxt, "gm"))
        bestWarn = `${GROUP_RANK_LABEL(q + 1)} terbaik imbang sempurna (${cut.nama} vs ${nxt.nama}): panitia tentukan manual di laga babak gugur.`;
      cands.slice(0, r).forEach((x) => seeds.push({ team_id: x.team_id, nama: x.nama, grup: x.grup, rank: q + 1 }));
    }
    if (bestWarn) problems.push(bestWarn);
    if (seeds.some((s) => !s)) problems.push("Ada grup yang jumlah timnya kurang.");
    const pairs = seeds.some((s) => !s) ? [] : pairFirstRound(seeds);
    return { ready: !problems.length, problems, pairs };
  }

  /* ---------- Top skor ---------- */
  // goals: [{player_id, team_id, jenis, nama, no}], scorerTeam: (goal) => team id pemain
  function topScorers(goals) {
    const map = {};
    goals.forEach((g) => { if (g.jenis === "bunuh_diri" || !g.player_id) return;
      const x = map[g.player_id] || (map[g.player_id] = { player_id: g.player_id, nama: g.nama, no: g.no, team_id: g.team_id, gol: 0, pen: 0 });
      x.gol++; if (g.jenis === "penalti") x.pen++; });
    return Object.values(map).sort((a, b) => b.gol - a.gol || a.pen - b.pen || String(a.nama).localeCompare(String(b.nama)));
  }

  const api = { LETTERS, BABAK, babakNama, babakKode, rondeCount, teamsInRound, bracketOrder, groupSizes, suggestFormat, formatInfo,
    drawGroups, roundRobin, seedSlots, slotLabel, pairFirstRound, buildMatches, autoSchedule, toMin, toTime,
    winner, isGladiator, fmtDetik, parseDetik, faseDariDetik, gladText, standings, knockoutFill, topScorers, uid };
  root.SFLM = api;
  if (typeof module !== "undefined") module.exports = api;
})(typeof window !== "undefined" ? window : globalThis);
