// Matches what the presenter says against the script, line by line. Pure logic, no DOM, so it can be tested in Node.
(function (root) {
  const STOP = new Set(("a an the to of and or in on it its is you your that this these those for so but at be been being we our us i me my " +
    "as with are was were can could would should will do does did by from have has had they them their there then than just very really also about into out up if").split(" "));
  const NUM = { zero: "0", one: "1", two: "2", three: "3", four: "4", five: "5", six: "6", seven: "7", eight: "8", nine: "9", ten: "10", eleven: "11", twelve: "12", twenty: "20" };

  const clean = (s) => s.toLowerCase().replace(/[\u2019']/g, "").replace(/[^a-z0-9]+/g, " ").trim();
  const keep = (w) => (w.length > 1 || /\d/.test(w)) && !STOP.has(w);
  const norm = (w) => NUM[w] || w;

  // Script side: one display word can yield 0..n tokens ("SC-401." gives sc and 401).
  function lineTokens(text) {
    const words = text.split(/\s+/).filter(Boolean);
    const tok = [];
    words.forEach((w, d) => clean(w).split(" ").filter(Boolean).map(norm).filter(keep).forEach((t) => tok.push({ w: t, d })));
    return { words, tok };
  }

  // Speech side: the recognizer spells acronyms out ("S S N", "e 5"), so glue those back together.
  function heardTokens(text) {
    let t = clean(text);
    if (!t) return [];
    t = t.replace(/\b([a-z]) (\d)\b/g, "$1$2").replace(/\b(?:[a-z] ){1,5}[a-z]\b/g, (m) => m.replace(/ /g, ""));
    return t.split(" ").map(norm).filter(keep);
  }

  function lev(a, b) {
    const m = a.length, n = b.length;
    let prev = Array.from({ length: n + 1 }, (_, i) => i);
    for (let i = 1; i <= m; i++) {
      const cur = [i];
      for (let j = 1; j <= n; j++) cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
      prev = cur;
    }
    return prev[n];
  }

  function eq(a, b) {
    if (a === b) return true;
    if (a.length >= 4 && b.length >= 4 && (a + "s" === b || b + "s" === a || a + "es" === b || b + "es" === a)) return true;
    if (a.length >= 5 && b.length >= 5 && Math.abs(a.length - b.length) <= 1 && lev(a, b) <= 1) return true;
    return a.length >= 8 && b.length >= 8 && lev(a, b) <= 2;
  }

  // Turns "Some text. [pause 3] More text." into say and pause items.
  function parseScript(text) {
    const items = [];
    text.split(/\[pause(?:\s+(\d+))?\]/i).forEach((chunk, i) => {
      if (i % 2 === 1) { items.push({ type: "pause", sec: chunk ? parseInt(chunk, 10) : 2 }); return; }
      chunk.trim().split(/(?<=[.?!])\s+/).filter(Boolean).forEach((s) => {
        const lt = lineTokens(s);
        items.push({ type: "say", text: s, words: lt.words, tok: lt.tok, seconds: Math.max(1.5, lt.words.length / 2.5) });
      });
    });
    return items;
  }

  // Greedy in-order match of the heard words (from index `from`) against one line. Heard words that do not fit are ignored.
  function align(line, heard, from) {
    let j = 0, count = 0, lastJ = -1, firstH = -1, lastH = from - 1;
    for (let h = from; h < heard.length; h++) {
      const lim = Math.min(line.tok.length, j + 4);
      for (let k = j; k < lim; k++) {
        if (eq(line.tok[k].w, heard[h])) { if (firstH < 0) firstH = h; j = k + 1; count++; lastJ = k; lastH = h; break; }
      }
    }
    return { count, lastJ, firstH, lastH, cov: line.tok.length ? count / line.tok.length : 0 };
  }

  function isComplete(line, a) {
    const n = line.tok.length;
    if (n === 0) return true;
    if (n <= 3) return a.count >= n;
    return a.count >= Math.ceil(n * 0.7) && a.lastJ >= n - (n >= 8 ? 3 : 2);
  }

  // st = { items, pos, hStart }. Moves pos forward when the heard words say the presenter is there. Never moves backward.
  // Returns the alignment of the line now being spoken (null at a pause line or past the end) so the UI can color words.
  function follow(st, heard) {
    for (let guard = 0; guard < 40; guard++) {
      const cur = st.items[st.pos];
      if (!cur || cur.type !== "say") return null;
      const a = align(cur, heard, st.hStart);
      if (isComplete(cur, a)) {
        st.pos++; st.hStart = a.lastH + 1;
        continue;
      }
      // Not finished, but the words heard after the last match may already belong to a later line: the presenter moved on.
      let best = null, seen = 0;
      for (let k = st.pos + 1; k < st.items.length && seen < 5; k++) {
        const it = st.items[k];
        if (it.type !== "say") continue;
        seen++;
        if (seen > 1 && it.tok.length < 2) continue;
        const b = align(it, heard, a.lastH + 1);
        if (b.count >= Math.min(it.tok.length, 3) && b.cov >= (seen === 1 ? 0.6 : 0.7)) { best = { k, b }; break; }
      }
      if (best) {
        st.pos = best.k; st.hStart = best.b.firstH;
        continue;
      }
      return a;
    }
    return null;
  }

  const api = { parseScript, heardTokens, follow, align, eq };
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else root.Follow = api;
})(typeof window !== "undefined" ? window : globalThis);
