// Sottotitoli dal vivo: riceve le righe lette sullo schermo e prepara la scheda per la finestrella.
// Gira nell'app nativa (JavaScriptCore) e nei test (Node). Niente DOM.
const Live = (() => {
  let C, G = [], known = new Map(), cur = null, id = 0, shown = [];
  const JA = /[ぁ-ゖァ-ヺー一-龯々]/g, ja = s => (s.match(JA) || []).length;
  const norm = s => (s.match(JA) || []).join('');
  function init(words, grammar, core) { C = core || Core; G = JSON.parse(grammar); C.build(JSON.parse(words)); return true; }
  function setKnown(json) { known = new Map(Object.entries(JSON.parse(json))); }
  // somiglianza 0..1 su coppie di caratteri: tollera qualche errore di lettura
  function sim(a, b) {
    a = norm(a); b = norm(b); if (!a || !b) return 0; if (a === b) return 1; if (a.length < 2 || b.length < 2) return 0;
    const m = new Map(); for (let i = 0; i < a.length - 1; i++) { const k = a.substr(i, 2); m.set(k, (m.get(k) || 0) + 1); }
    let n = 0; for (let i = 0; i < b.length - 1; i++) { const k = b.substr(i, 2), v = m.get(k) || 0; if (v) { n++; m.set(k, v - 1); } }
    return 2 * n / (a.length + b.length - 2);
  }
  function clean(t) {
    return t.normalize('NFKC').replace(/[（(\[［〔【][^）)\]］〕】]{0,14}[）)\]］〕】]/g, '').replace(/[♪♫~〜→⇒≫《》<>«»]/g, '').replace(/\s+/g, ' ')
      .replace(/([^\x00-\x7f]) +(?=[^\x00-\x7f])/g, '$1').replace(/!/g, '！').replace(/\?/g, '？').trim();
  }
  const mine = t => { const n = norm(t); return n && shown.some(s => { const m = norm(s); return m === n || (n.length > 1 && m.includes(n)) || sim(t, s) > .72; }); };
  // righe: {t testo, x,y,w,h in frazioni dello schermo con origine in alto a sinistra}
  function compose(lines) {
    let L = lines.map(l => ({...l, t: clean(l.t)})).filter(l => ja(l.t) && (l.t.match(/[A-Za-zÀ-ÿ]/g) || []).length < 3 && !/^\d{1,2}:\d\d/.test(l.t));
    const own = L.filter(l => mine(l.t)); L = L.filter(l => !own.includes(l)); if (!L.length) return {t: '', own: own.length > 0};
    const vert = l => l.h > l.w * 1.4 && norm(l.t).length > 1, vs = L.filter(vert); const V = vs.reduce((a, l) => a + norm(l.t).length, 0) * 2 > L.reduce((a, l) => a + norm(l.t).length, 0);
    L = L.filter(l => vert(l) === V || norm(l.t).length === 1); const th = l => V ? l.w : l.h, max = Math.max(...L.map(th));
    L = L.filter(l => th(l) > max * .55 || !C.isKana(norm(l.t))); // le righe sottili di soli kana sono furigana
    L.sort((a, b) => V ? b.x - a.x : Math.abs(a.y - b.y) < max * .5 ? a.x - b.x : a.y - b.y);
    return {t: L.map(l => l.t).join(' ').replace(/([^\x00-\x7f]) (?=[^\x00-\x7f])/g, (m, a) => /[。！？、…]/.test(a) ? a : a + ' ').slice(0, 160), own: own.length > 0};
  }
  function card(text) {
    const toks = C.analyze(text), words = [], seen = new Set();
    for (const t of toks) {
      if (!t.w || seen.has(t.w.id)) continue; seen.add(t.w.id);
      words.push({w: t.w.w, r: t.w.r === t.w.w ? '' : t.w.r, g: t.w.g, f: t.s, l: t.l || '', s: known.get(t.w.id) || '', o: t.role});
    }
    words.sort((a, b) => (a.s === 'k') - (b.s === 'k'));
    const role = t => t.t === 'p' ? 'p' : t.t === 'x' ? 'x' : t.t === 'u' ? 'u' : /^verbo/.test(t.role) ? 'v' : /^aggettivo/.test(t.role) ? 'a' : 'n';
    const segs = []; for (const t of toks) for (const [s, r] of C.ruby(t.s, t.r)) segs.push({s, r: r || '', o: role(t)});
    return {jp: text, rom: toks.map(t => t.r ? C.romaji(t.r) : t.t === 'x' ? '' : C.isKana(t.s) ? C.romaji(t.s) : '·').filter(Boolean).join(' '), segs, words, rules: C.rules(text, toks, G).slice(0, 3).map(g => ({t: g.t, e: g.e}))};
  }
  // restituisce '' se non è cambiato nulla, altrimenti la scheda; up = correzione della battuta già mostrata
  function push(json) {
    const {t, own} = compose(JSON.parse(json)); const n = norm(t); if (!n) return '';
    const c0 = cur ? norm(cur.jp) : '', part = c0.length > 2 && n.length > 2 && (n.includes(c0) || c0.includes(n));
    if (cur && (part || sim(t, cur.jp) > .6)) { // stessa battuta letta di nuovo: tengo la lettura più completa
      if (c0.length >= n.length || (own && !part)) return ''; const c = card(t); cur = {...c, id: cur.id, up: true};
    } else { if (n.length === 1 && !/[一-龯！？]/.test(t)) return ''; cur = {...card(t), id: ++id, up: false}; }
    shown = [cur.jp, ...cur.words.map(w => w.w), ...cur.words.map(w => w.r).filter(Boolean)];
    return JSON.stringify(cur);
  }
  // testi giapponesi disegnati nella finestrella in questo momento
  function onScreen(json) { shown = JSON.parse(json); }
  function reset() { cur = null; shown = []; }
  return {init, setKnown, push, card: t => JSON.stringify(card(t)), onScreen, reset, sim, compose};
})();
if (typeof module !== 'undefined') module.exports = Live;
