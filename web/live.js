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

  // ---------- stato della finestrella ----------
  // L'app manda eventi e riceve istruzioni: scene (cosa disegnare), translate, save, pause, lines, options, read, store.
  const OPT = {area: 'auto', furi: true, roma: false, it: true, words: true};
  const AREAS = {auto: [[0, .68, 1, .32], [.76, .04, .24, .64]], basso: [[0, .68, 1, .32]], destra: [[.72, 0, .28, 1]], ovunque: [[0, 0, 1, 1]]};
  const INK = '#ffffff', SOFT = '#c2c2c2', GOLD = '#f2c766', TINT = {v: '#ff948a', a: '#f2c766', p: '#80bfff'}, W = 1280, H = 660, X = 44, Y = 26;
  let opt = {...OPT}, list = [], at = null, front = false;
  const run = (s, z, c, b) => ({s, z, c, b: !!b}), text = (runs, h, o) => ({k: 'text', x: X, w: W - 2 * X, h, runs, ...o});
  const ruby = (c, h, size, furi, o) => ({k: 'ruby', x: X, w: W - 2 * X, h, size, one: .72, furi, segs: c.segs.map(g => ({s: g.s, r: g.r, c: TINT[g.o] || INK})), ...o});
  function scene() {
    const i = at ?? list.length - 1, c = list[i], items = [];
    if (!c) { shown = []; return {w: W, h: H, bg: '#171212', items: [text([run('Aspetto i sottotitoli in giapponese', 48, SOFT, true)], 120, {y: H / 2 - 60})]}; }
    shown = [c.jp, ...c.words.flatMap(w => [w.w, w.r, w.f]).filter(Boolean)];
    if (at === null) {
      const ws = opt.words ? c.words.filter(w => w.s !== 'k').slice(0, 3) : [], rows = ws.length * 58, it = opt.it ? 132 : 0, ro = opt.roma ? 48 : 0;
      items.push(ruby(c, H - 2 * Y - rows - it - ro - 12, 104, opt.furi, {y: Y}));
      if (ro) items.push(text([run(c.rom, 34, SOFT)], ro));
      if (it) items.push(text([run(c.it || '…', 50, INK, true)], it - 8, {dy: 4}));
      ws.forEach((w, n) => items.push(text([run(w.w, 38, INK, true), ...(w.r ? [run('  ' + w.r, 30, SOFT)] : []), run('  ' + w.g, 35, GOLD)], 56, {y: H - Y - rows + n * 58})));
    } else {
      items.push(text([run(`${i + 1}/${list.length}`, 28, SOFT)], 40, {y: Y, right: true}), ruby(c, 150, 58, true, {y: Y, w: W - 2 * X - 130}));
      if (c.it) items.push(text([run(c.it, 36, INK, true)], 50, {dy: 4}));
      const r = [];
      for (const w of c.words.slice(0, 5)) { r.push(run(w.f, 30, INK, true)); if (w.l) r.push(run(`  ${w.l}, da ${w.w}`, 30, SOFT)); r.push(run((w.r ? ` (${w.r})  ` : '  ') + w.g + '\n', 30, w.s === 'k' ? SOFT : GOLD)); }
      for (const g of c.rules.slice(0, 2)) r.push(run(g.t + '. ', 30, TINT.p, true), run(g.e + '\n', 30, SOFT));
      items.push(text(r, 0, {dy: 8})); // altezza 0: fino al bordo inferiore
    }
    return {w: W, h: H, bg: '#171212', items};
  }
  const rowsOut = () => list.slice(-40).reverse().map(c => ({id: c.id, jp: c.jp, it: c.it || ''}));
  const read = () => ({rects: AREAS[opt.area] || AREAS.auto, minText: .02, minConfidence: .25, interval: .28, stale: 3, maxSide: 1280});
  const options = () => [
    {id: 'area', label: 'Dove sono i sottotitoli', value: opt.area, choices: [['auto', 'Automatico'], ['basso', 'In basso'], ['destra', 'A destra'], ['ovunque', 'Ovunque']].map(([id, label]) => ({id, label}))},
    {id: 'furi', label: 'Furigana', on: opt.furi}, {id: 'roma', label: 'Romaji', on: opt.roma}, {id: 'it', label: 'Traduzione italiana', on: opt.it}, {id: 'words', label: 'Parole che non sai ancora', on: opt.words}];
  const DEMO = [['絶対に諦めない！', 'Non mi arrenderò mai!'], ['お前はもう死んでいる。', 'Tu sei già morto.'], ['日本語が話せるようになりたいです。', 'Voglio arrivare a parlare giapponese.']];
  function add(c) {
    if (c.up && list.length && list[list.length - 1].id === c.id) list[list.length - 1] = c; else list.push(c);
    if (list.length > 200) { list.shift(); if (at !== null) at = Math.max(0, at - 1); }
  }
  function event(type, json) {
    const d = JSON.parse(json || 'null'), out = {};
    if (type === 'start') { for (const k in OPT) if (d && typeof d[k] === typeof OPT[k]) opt[k] = d[k]; Object.assign(out, {scene: scene(), options: options(), read: read(), lines: rowsOut()}); }
    else if (type === 'known') known = new Map(Object.entries(d));
    else if (type === 'front') front = d;
    else if (type === 'lines') { // con l'app a tutto schermo si leggerebbe la pagina di studio
      const r = front ? '' : push(json); if (r) { const c = JSON.parse(r); add(c); out.translate = c.jp; out.lines = rowsOut(); if (at === null) out.scene = scene(); else shown = [...shown, c.jp]; }
    } else if (type === 'translated') { let hit = false; list.forEach((c, i) => { if (c.jp === d.jp) { c.it = d.it; hit = hit || i === (at ?? list.length - 1); } }); out.lines = rowsOut(); if (hit) out.scene = scene(); }
    else if (type === 'play') { at = d || !list.length ? null : list.length - 1; if (at !== null) out.save = {jp: list[at].jp, it: list[at].it || ''}; out.scene = scene(); } // ciò che ti fermi a capire finisce tra le tue battute
    else if (type === 'skip') { if (list.length) { at = Math.min(list.length - 1, Math.max(0, (at ?? list.length - 1) + d)); out.pause = true; out.scene = scene(); } }
    else if (type === 'option') { opt[d.id] = typeof OPT[d.id] === 'boolean' ? d.value === 'true' : d.value; Object.assign(out, {scene: scene(), options: options(), read: read(), store: JSON.stringify(opt)}); }
    else if (type === 'demo') { DEMO.forEach(([jp, it], i) => add({...card(jp), id: 1e6 + i, it})); out.scene = scene(); out.lines = rowsOut(); }
    return JSON.stringify(out);
  }
  return {init, event, setKnown, push, card: t => JSON.stringify(card(t)), onScreen, reset, sim, compose};
})();
if (typeof module !== 'undefined') module.exports = Live;
