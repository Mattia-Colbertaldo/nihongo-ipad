// Motore puro (niente DOM): kana, coniugazioni, analisi della frase, ripetizione dilazionata.
const Core = (() => {
  // ---------- kana ----------
  const HIRA = {
    あ:'a',い:'i',う:'u',え:'e',お:'o',か:'ka',き:'ki',く:'ku',け:'ke',こ:'ko',さ:'sa',し:'shi',す:'su',せ:'se',そ:'so',
    た:'ta',ち:'chi',つ:'tsu',て:'te',と:'to',な:'na',に:'ni',ぬ:'nu',ね:'ne',の:'no',は:'ha',ひ:'hi',ふ:'fu',へ:'he',ほ:'ho',
    ま:'ma',み:'mi',む:'mu',め:'me',も:'mo',や:'ya',ゆ:'yu',よ:'yo',ら:'ra',り:'ri',る:'ru',れ:'re',ろ:'ro',わ:'wa',を:'wo',ん:'n',
    が:'ga',ぎ:'gi',ぐ:'gu',げ:'ge',ご:'go',ざ:'za',じ:'ji',ず:'zu',ぜ:'ze',ぞ:'zo',だ:'da',ぢ:'di',づ:'du',で:'de',ど:'do',
    ば:'ba',び:'bi',ぶ:'bu',べ:'be',ぼ:'bo',ぱ:'pa',ぴ:'pi',ぷ:'pu',ぺ:'pe',ぽ:'po',
    きゃ:'kya',きゅ:'kyu',きょ:'kyo',しゃ:'sha',しゅ:'shu',しょ:'sho',ちゃ:'cha',ちゅ:'chu',ちょ:'cho',にゃ:'nya',にゅ:'nyu',にょ:'nyo',
    ひゃ:'hya',ひゅ:'hyu',ひょ:'hyo',みゃ:'mya',みゅ:'myu',みょ:'myo',りゃ:'rya',りゅ:'ryu',りょ:'ryo',ぎゃ:'gya',ぎゅ:'gyu',ぎょ:'gyo',
    じゃ:'ja',じゅ:'ju',じょ:'jo',びゃ:'bya',びゅ:'byu',びょ:'byo',ぴゃ:'pya',ぴゅ:'pyu',ぴょ:'pyo',
  };
  const SMALL = {ぁ:'a',ぃ:'i',ぅ:'u',ぇ:'e',ぉ:'o',ふぁ:'fa',ふぃ:'fi',ふぇ:'fe',ふぉ:'fo',てぃ:'ti',でぃ:'di',うぃ:'wi',うぇ:'we',うぉ:'wo',ちぇ:'che',しぇ:'she',じぇ:'je',ゔ:'vu',ゃ:'ya',ゅ:'yu',ょ:'yo'};
  const ALL = {...HIRA, ...SMALL};
  const toHira = s => s.replace(/[ァ-ヴ]/g, c => String.fromCharCode(c.charCodeAt(0) - 0x60));
  const toKata = s => s.replace(/[ぁ-ゔ]/g, c => String.fromCharCode(c.charCodeAt(0) + 0x60));
  function romaji(str) {
    const s = toHira(str); let o = '';
    for (let i = 0; i < s.length;) {
      if (s[i] === 'っ') { const n = ALL[s.substr(i + 1, 2)] || ALL[s[i + 1]] || ''; o += n.startsWith('ch') ? 't' : (n[0] || ''); i++; continue; }
      if (s[i] === 'ー') { o += o.slice(-1); i++; continue; }
      const two = ALL[s.substr(i, 2)];
      if (two && s[i + 1]) { o += two; i += 2; continue; }
      if (s[i] === 'ん' && /[あいうえおやゆよ]/.test(s[i + 1] || '')) { o += "n'"; i++; continue; }
      o += ALL[s[i]] ?? s[i]; i++;
    }
    return o.replace(/di/g, 'ji').replace(/du/g, 'zu');
  }
  const R2K = (() => {
    const m = {}; for (const [k, r] of Object.entries(SMALL)) if (k.length > 1) m[r] = k;
    for (const [k, r] of Object.entries(HIRA)) m[r] = k;
    Object.assign(m, {si:'し',ti:'ち',tu:'つ',hu:'ふ',zi:'じ',sya:'しゃ',syu:'しゅ',syo:'しょ',tya:'ちゃ',tyu:'ちゅ',tyo:'ちょ',zya:'じゃ',zyu:'じゅ',zyo:'じょ',jya:'じゃ',jyu:'じゅ',jyo:'じょ',o:'お','-':'ー'});
    return m;
  })();
  function kanaFromRomaji(str) {
    const words = str.toLowerCase().normalize('NFC').replace(/[āâ]/g,'aa').replace(/[ūû]/g,'uu').replace(/[ēê]/g,'ee').replace(/[ōô]/g,'ou').replace(/[īî]/g,'ii').split(/(\s+)/);
    return words.map(w => {
      if (w === 'wa') return 'は'; if (w === 'o') return 'を'; if (w === 'e') return 'へ';
      let o = '';
      for (let i = 0; i < w.length;) {
        if (/[bcdfghjklmpqrstvwxyz]/.test(w[i]) && (w[i] === w[i + 1] || (w[i] === 't' && w[i + 1] === 'c'))) { o += 'っ'; i++; continue; }
        if (w[i] === 'n' && w[i + 1] === "'") { o += 'ん'; i += 2; continue; }
        if (w[i] === 'n' && !/[aiueoy]/.test(w[i + 1] || '')) { o += 'ん'; i += w[i + 1] === 'n' ? 1 : 1; continue; }
        let hit = false;
        for (let n = 3; n; n--) { const k = R2K[w.substr(i, n)]; if (k && w.substr(i, n).length === n) { o += k; i += n; hit = true; break; } }
        if (!hit) { o += ({'.':'。',',':'、','?':'？','!':'！'})[w[i]] ?? (/\s/.test(w[i]) ? '' : w[i]); i++; }
      }
      return o;
    }).join('');
  }

  // ---------- coniugazioni ----------
  const COL = {う:'わいえお',く:'かきけこ',ぐ:'がぎげご',す:'さしせそ',つ:'たちてと',ぬ:'なにねの',ぶ:'ばびべぼ',む:'まみめも',る:'らりれろ'};
  const TE = {う:'って',つ:'って',る:'って',く:'いて',ぐ:'いで',す:'して',ぬ:'んで',ぶ:'んで',む:'んで'};
  const MASU = [['ます','cortese'],['ました','passato cortese'],['ません','negativo cortese'],['ませんでした','passato negativo cortese'],['ましょう','«facciamo», cortese'],['ませんか','invito cortese'],
    ['たい','voler fare'],['たくない','non voler fare'],['たかった','volevo fare'],['たくて','volendo fare'],['ながら','mentre'],['そう','sembra che stia per'],['すぎる','troppo'],['すぎた','ho fatto troppo'],['すぎ','troppo'],
    ['やすい','facile da'],['にくい','difficile da'],['なさい','ordine gentile'],['に','per fare (scopo)'],['たがる','(altri) vuole fare'],['方','modo di']];
  const NAI = [['ない','negativo'],['なかった','passato negativo'],['なくて','non… e / perché non'],['ないで','senza fare / non fare!'],['なければ','se non'],['なきゃ','devo (se non… non va)'],['なくちゃ','devo'],['なくても','anche se non'],['ないと','se non / devo'],['なければならない','dovere'],['ず','senza (formale)'],['ねえ','negativo rude'],['ん','negativo rude o antico'],['なく','non']];
  const TEX = [['','forma in て: e poi / richiesta'],['いる','azione in corso o stato'],['る','sta facendo (parlato)'],['いた','stava facendo'],['た','stava facendo (parlato)'],['います','sta facendo, cortese'],['いました','stava facendo, cortese'],['いない','non sta facendo'],['ない','non sta facendo (parlato)'],['いて','stando a'],['いません','non sta facendo, cortese'],['んの','stai facendo…? (parlato rude)'],
    ['ください','per favore, fai'],['くれ','fai per me! (rude)'],['くれる','lo fa per me'],['くれた','l\'ha fatto per me'],['くれて','facendolo per me'],['くれない','non lo fa per me / me lo fai?'],['もらう','me lo faccio fare'],['もらった','me lo sono fatto fare'],['もらえる','posso farmelo fare'],['あげる','lo faccio per te'],['あげた','l\'ho fatto per qualcuno'],['やる','te la faccio vedere io / lo faccio'],
    ['しまう','finire per, purtroppo'],['しまった','è successo, purtroppo'],['みる','provare a'],['みた','ho provato a'],['みろ','prova a!'],['みたい','voglio provare a'],['みて','prova a…'],['おく','fare in anticipo'],['おいて','fai in anticipo / lascia così'],['おけ','fallo e tienilo pronto!'],['ある','è stato fatto e resta così'],['ほしい','voglio che tu faccia'],
    ['はいけない','non si deve'],['はだめ','non si deve'],['もいい','si può'],['も','anche se'],['から','dopo aver'],['くる','fare e tornare / cominciare a'],['きた','ha cominciato a / è venuto facendo'],['いく','andare facendo / continuare a'],['いった','se n\'è andato facendo'],['よかった','meno male che'],['ごめん','scusa se'],['いこう','andiamo facendo'],['いられない','non posso restare a']];
  const TAX = [['','passato'],['ら','se / quando'],['り','fare cose come'],['ことがある','aver già fatto'],['ほうがいい','faresti meglio a']];
  const ICH = [['る',''],['ます','cortese'],['ました','passato cortese'],['ません','negativo cortese'],['ない','negativo'],['なかった','passato negativo'],['た','passato'],['て','e poi / perché'],['ている','in corso o stato'],['てる','in corso o stato'],['てた','era in corso'],['たら','se / quando'],['ば','se'],['なければ','se non'],['なくて','non… e'],['たい','voler'],['ように','affinché'],['ちゃった','purtroppo è successo'],['てしまった','purtroppo è successo']];

  function conj(word, cls) { // → [[forma, etichetta]]
    const out = [[word, '']]; const p = (f, l) => out.push([f, l]);
    if (cls === 'i' || cls === 'ii') {
      const b = cls === 'ii' ? 'よ' : word.slice(0, -1);
      for (const [f, l] of [['くない','negativo'],['かった','passato'],['くなかった','passato negativo'],['くて','e / perché'],['く','avverbio, o «diventare» con なる'],['ければ','se è'],['かったら','se fosse'],['さ','la qualità: nome'],['そう','ha l\'aria di essere'],['すぎる','troppo'],['くなる','diventare'],['くなった','è diventato'],['くなりたい','voler diventare'],['くないです','negativo cortese'],['くありません','negativo cortese'],['くても','anche se'],['くなって','diventando']]) p(b + (cls === 'ii' && f === 'そう' ? 'さそう' : f), l);
      if (/[あかがさたなばまらわ]い$/.test(word)) p(word.slice(0, -2) + ({あ:'え',か:'け',が:'げ',さ:'せ',た:'て',な:'ね',ば:'べ',ま:'め',ら:'れ',わ:'え'})[word.at(-2)] + 'え', 'forma rude parlata');
      if (/[ごう]い$/.test(word) && /すごい|ひどい/.test(word)) p(word.slice(0, -2) + 'げえ', 'forma rude parlata');
      return out;
    }
    if (cls === 'n') { for (const [f, l] of [['な','davanti a un nome'],['に','avverbio'],['じゃない','negativo'],['だった','passato'],['じゃなかった','passato negativo']]) p(word + f, l); return out; }
    let S, stem, nai, te, eb, vol, pot, pas, cau, imp;
    if (cls === 's' || cls === 'S') {
      S = cls === 's' ? word : word.slice(0, -2);
      if (cls === 's') p(S + 'する', 'farlo: verbo');
      stem = S + 'し'; nai = S + 'し'; te = S + 'して'; eb = S + 'すれば'; vol = S + 'しよう'; pot = S + 'でき'; pas = S + 'され'; cau = S + 'させ'; imp = S + 'しろ';
      p(S + 'せず', 'senza (formale)');
    } else if (cls === 'k') {
      const kj = word[0] === '来'; const [a, b, c] = kj ? ['来','来','来'] : ['き','こ','く'];
      stem = a; nai = b; te = a + 'て'; eb = c + 'れば'; vol = b + 'よう'; pot = b + 'られ'; pas = null; cau = b + 'させ'; imp = b + 'い';
    } else if (cls === '1') {
      S = word.slice(0, -1); stem = nai = S; te = S + 'て'; eb = S + 'れば'; vol = S + 'よう'; pot = S + 'られ'; pas = null; cau = S + 'させ'; imp = S + 'ろ'; p(S + 'られる', 'passivo o potenziale');
    } else {
      const u = word.at(-1), c = COL[u]; S = word.slice(0, -1);
      stem = S + (cls === '5a2' ? 'い' : c[1]); nai = cls === '5a' ? '' : S + c[0]; te = S + (cls === '5iku' ? 'って' : TE[u]);
      eb = S + c[2] + 'ば'; vol = S + c[3] + 'う'; pot = S + c[2]; pas = S + c[0] + 'れ'; cau = S + c[0] + 'せ'; imp = S + c[2];
      if (cls === '5a') pot = pas = cau = null;
    }
    const ta = te.slice(0, -1) + (te.at(-1) === 'で' ? 'だ' : 'た'), cha = te.slice(0, -1) + (te.at(-1) === 'で' ? 'じゃ' : 'ちゃ'), to = te.slice(0, -1) + (te.at(-1) === 'で' ? 'ど' : 'と');
    for (const [f, l] of MASU) p(stem + f, l);
    if (cls !== '5a') { p(stem, 'radice del verbo'); for (const [f, l] of NAI) if (!(cls === 's' || cls === 'S') || (f !== 'ず' && f !== 'ん')) p(nai + f, l); }
    for (const [f, l] of TEX) p(te + f, l);
    for (const [f, l] of TAX) p(ta + f, l);
    p(cha + 'う', 'finire per, purtroppo (parlato)'); p(cha + 'った', 'è successo, purtroppo (parlato)'); p(cha + 'だめ', 'non si deve (parlato)'); p(cha + 'いけない', 'non si deve (parlato)'); p(cha + 'って', 'purtroppo… e (parlato)');
    p(to + 'く', 'fare in anticipo (parlato)'); p(to + 'いて', 'fai in anticipo (parlato)'); p(to + 'け', 'fallo e tienilo pronto! (parlato)');
    p(eb, 'se'); p(vol, '«facciamo», intenzione'); p(vol + 'か', '«facciamo?»'); p(imp, 'ordine duro'); p(word + 'な', 'divieto duro'); p(word + 'ことができる', 'essere in grado di');
    if (cls === '1' || cls === 'k') p(imp + 'よ', 'ordine');
    for (const [b, n] of [[pot, 'potenziale: riuscire a'], [pas, 'passivo: subire'], [cau, 'causativo: far fare']]) if (b) for (const [f, l] of ICH) p(b + f, n + (l ? ' · ' + l : ''));
    if (cls === '1') for (const f of ['れる','れない','れた']) p(S + f, 'potenziale (parlato)');
    return out;
  }

  // ---------- particelle ed elementi grammaticali ----------
  const FN = {
    は:'tema: «quanto a…» (si legge wa)',が:'soggetto; o «ma» a fine frase',を:'oggetto dell\'azione (si legge o)',に:'punto preciso: a, in, verso',で:'luogo dell\'azione, mezzo',と:'e, con; chiude una citazione',の:'di; o rende nome un\'azione',も:'anche; neanche',へ:'verso (si legge e)',や:'e (tra gli altri)',か:'domanda; oppure',ね:'vero?, eh',よ:'enfasi: guarda che',な:'riflessione, o divieto dopo il verbo',ぞ:'enfasi rude',ぜ:'enfasi rude',わ:'enfasi dolce',さ:'riempitivo: insomma',
    から:'da; perché',まで:'fino a',より:'più di, rispetto a',ので:'siccome',のに:'nonostante, eppure',けど:'ma, però',けれど:'ma, però',って:'citazione: «che…», parlato',でも:'ma; anche',には:'in, per (con tema)',では:'in (con tema)',とは:'quanto a «…»',にも:'anche a, anche in',とか:'per esempio',しか:'solo (con negativo)',だけ:'solo',
    です:'è, cortese',でした:'era, cortese',だ:'è, informale',だった:'era',だよ:'è, con enfasi',じゃない:'non è',ではない:'non è',じゃなかった:'non era',ではありません:'non è, cortese',じゃありません:'non è, cortese',だろう:'probabilmente',だろ:'no?, vero?',でしょう:'probabilmente',でしょ:'no?, vero?',ですか:'è…?, cortese',なら:'se si tratta di',だって:'perché; anche',
    んだ:'il fatto è che…',んです:'il fatto è che…',んだよ:'il fatto è che…',のだ:'il fatto è che…',なんだ:'il fatto è che è…',んですか:'come mai…?',んじゃない:'non è che…?',んだけど:'il fatto è che…, ma',かもしれない:'forse',かも:'forse',みたい:'come, sembra',みたいな:'come, del tipo',みたいだ:'sembra',ような:'come',ように:'affinché; in modo che',ようだ:'sembra',らしい:'pare che',そうだ:'dicono che; giusto!',はず:'dovrebbe',はずだ:'dovrebbe',ために:'per, allo scopo di',について:'riguardo a',として:'in quanto, come',によって:'a seconda di, da parte di',なんて:'uno come…, robe come',ばかり:'solo; appena',ながら:'mentre',こと:'cosa, fatto; il fare',ことがある:'è capitato di',ことができる:'essere in grado di',ところ:'momento, punto',まま:'lasciando così',ほど:'al punto che',くらい:'circa, tanto da',ぐらい:'circa, tanto da',
    'さん':'signor, signora','ちゃん':'vezzeggiativo','くん':'suffisso per ragazzi','さま':'onorifico alto','様':'onorifico alto','君':'tu; suffisso per ragazzi','たち':'plurale di persone','達':'plurale di persone','お':'prefisso di cortesia','ご':'prefisso di cortesia',
    ああ:'ah',あっ:'ah!',ええ:'sì; eh?',え:'eh?',おい:'ehi!',ほら:'guarda!',まあ:'beh',なあ:'senti…',ねえ:'senti…',さあ:'su, forza',うん:'sì',ううん:'no',じゃ:'allora',じゃあ:'allora',では:'allora; in',くそ:'maledizione',ちくしょう:'maledizione',この野郎:'bastardo!',てめえ:'tu (offensivo)',なんで:'perché?',なにか:'qualcosa',なにも:'niente',どうしよう:'e adesso che faccio?',しょうがない:'non c\'è niente da fare',仕方ない:'non c\'è niente da fare',頑張れ:'forza!, dacci dentro!',いただきます:'buon appetito (prima di mangiare)',ごちそうさま:'grazie del pasto',いらっしゃいませ:'benvenuti (nei negozi)',なんだって:'che cosa?!',何だって:'che cosa?!',もういい:'basta così',
  };
  const NUM = {"三人":["さんにん","3 persone"],"四人":["よにん","4 persone"],"五人":["ごにん","5 persone"],"六人":["ろくにん","6 persone"],"七人":["しちにん","7 persone"],"八人":["はちにん","8 persone"],"九人":["きゅうにん","9 persone"],"十人":["じゅうにん","10 persone"],"一時":["いちじ","ore 1"],"二時":["にじ","ore 2"],"三時":["さんじ","ore 3"],"四時":["よじ","ore 4"],"五時":["ごじ","ore 5"],"六時":["ろくじ","ore 6"],"七時":["しちじ","ore 7"],"八時":["はちじ","ore 8"],"九時":["くじ","ore 9"],"十時":["じゅうじ","ore 10"],"十一時":["じゅういちじ","ore 11"],"十二時":["じゅうにじ","ore 12"],"五分":["ごふん","5 minuti"],"十分":["じゅっぷん","10 minuti"],"十五分":["じゅうごふん","15 minuti"],"二十分":["にじゅっぷん","20 minuti"],"三十分":["さんじゅっぷん","30 minuti"],"四十分":["よんじゅっぷん","40 minuti"],"五十分":["ごじゅっぷん","50 minuti"]};
  const PART = new Set('は が を に で と の も へ や か ね よ な ぞ ぜ わ さ から まで より ので のに けど けれど って には では とは にも とか しか だけ です でした だ だった だよ じゃない ではない じゃなかった だろう だろ でしょう でしょ ですか なら んだ んです んだよ のだ なんだ んですか んじゃない んだけど かもしれない かも みたい みたいな みたいだ ような ように ようだ らしい そうだ はず はずだ ために について として によって なんて ばかり ほど くらい ぐらい まま さん ちゃん くん さま 様 たち 達 ではありません じゃありません'.split(' '));
  const isKanji = c => /[一-龯々〆ヶ]/.test(c), isKana = s => /^[ぁ-ゖァ-ヺー]+$/.test(s);
  const ROLE = {'1':'verbo','5':'verbo','5a':'verbo','5iku':'verbo','5a2':'verbo','5h':'verbo',k:'verbo',S:'verbo',s:'nome (+ する)',i:'aggettivo in い',ii:'aggettivo in い',n:'aggettivo in な',na:'aggettivo in な'};

  let IDX = null, MAX = 0;
  function build(words) {
    IDX = new Map(); MAX = 0;
    const put = (f, e) => { if (!f) return; MAX = Math.max(MAX, f.length); const a = IDX.get(f); if (a) { if (a.length < 6) a.push(e); } else IDX.set(f, [e]); };
    for (const w of words) {
      const c = w.c === 'na' ? 'n' : w.c; const A = c ? conj(w.w, c) : [[w.w, '']], B = c ? conj(w.r, c) : [[w.r, '']];
      const kana = w.w !== w.r;
      if (w.c === 'k') { A.forEach(([f, l], i) => put(f, {w, l, r: B[i]?.[0] || f})); }
      else A.forEach(([f, l], i) => put(f, {w, l, r: B[i][0]}));
      if (kana && (w.r.length > 1)) B.forEach(([f, l]) => put(f, {w, l, r: f, k: 1}));
      const alt = toKata(w.r); if (kana && isKana(w.r) && w.r.length > 1 && !c) put(alt, {w, l: '', r: w.r, k: 1});
    }
    for (const [f, d] of Object.entries(FN)) { MAX = Math.max(MAX, f.length); const e = {fn: d, p: PART.has(f), r: f === '達' ? 'たち' : f === '様' ? 'さま' : f === '君' ? 'くん' : f}; const a = IDX.get(f); a ? a.unshift(e) : IDX.set(f, [e]); }
    for (const [f, [r, d]] of Object.entries(NUM)) IDX.set(f, [{fn: d, r}, ...(IDX.get(f) || [])]);
    return IDX.size;
  }
  // Viterbi: percorso di costo minimo. k = tipo del pezzo precedente (0 inizio/punteggiatura, 1 parola, 2 particella, 3 ignoto)
  function analyze(text) {
    const s = text.replace(/\s+/g, ' '); const n = s.length;
    const best = Array.from({length: n + 1}, () => [null, null, null, null]); best[0][0] = {c: 0};
    const relax = (i, j, from, k, cost, tok) => { const c = best[i][from].c + cost; if (!best[j][k] || c < best[j][k].c) best[j][k] = {c, i, from, tok}; };
    for (let i = 0; i < n; i++) for (let f = 0; f < 4; f++) {
      if (!best[i][f]) continue; const ch = s[i];
      if (!/[ぁ-ゖァ-ヺー一-龯々]/.test(ch)) { let j = i + 1; const lat = /[A-Za-z0-9０-９]/; if (lat.test(ch)) while (j < n && lat.test(s[j])) j++; relax(i, j, f, 0, 1, {s: s.slice(i, j), t: 'x'}); continue; }
      for (let L = Math.min(MAX, n - i); L > 0; L--) {
        const sub = s.substr(i, L), es = IDX.get(sub); if (!es) continue;
        for (const e of es) {
          const part = !!e.p; let c = part ? 6 : 9;
          if (e.fn && !part) c = 8;
          if (part) { if (f === 0) c += L > 1 ? 3 : 9; if (f === 2) c += 2; if (f === 3) c -= 1; }
          else {
            if (e.w) { if (L === 1 && isKana(sub)) c += 14; else if (e.k) c += L === 2 ? 5 : 2; if (e.l === 'radice del verbo') c += L === 1 ? 9 : 4; if (/rude o antico/.test(e.l)) c += 5; if (e.w.l === 4) c += .3; if (f === 1) c += 3; if (/\(contatore\)|suffisso/.test(e.w.g) && f !== 1 && !/[0-9０-９一二三四五六七八九十百千万何数]/.test(s[i - 1] || '')) c += 4; if (f === 1 && /[0-9０-９一二三四五六七八九十百千万何数]/.test(s[i - 1] || '') && L === 1) c -= /\(contatore|orario|calendario|suffisso|del mese|minuti/.test(e.w.g) ? 5 : 0; }
            if (/^[おご]$/.test(sub)) c += 6;
          }
          relax(i, i + L, f, part ? 2 : 1, c, {s: sub, e, t: part ? 'p' : 'w'});
        }
      }
      // sconosciuto: una sequenza dello stesso tipo di carattere
      const kind = isKanji(ch) ? /[一-龯々]/ : /[ァ-ヺー]/.test(ch) ? /[ァ-ヺー]/ : /[ぁ-ゖ]/;
      let j = i; while (j < n && kind.test(s[j]) && j - i < 12) { j++; const len = j - i; const kata = /[ァ-ヺ]/.test(ch); relax(i, j, f, 3, kata ? 14 + (j < n && kind.test(s[j]) ? 20 : 0) : isKanji(ch) ? 14 + len * 3 : 14 + len * 7, {s: s.slice(i, j), t: 'u'}); }
    }
    let k = 0, b = null; best[n].forEach((x, i) => { if (x && (!b || x.c < b.c)) { b = x; k = i; } });
    const out = []; let pos = n; while (pos > 0) { const x = best[pos][k]; out.unshift(x.tok); pos = x.i; k = x.from; }
    const merged = [];
    for (const t of out) { const p = merged.at(-1); if (t.t === 'u' && p?.t === 'u') p.s += t.s; else merged.push({...t}); }
    return merged.map(t => {
      if (t.t === 'w' || t.t === 'p') {
        const e = t.e;
        if (e.fn) return {s: t.s, t: t.t, r: e.r, g: e.fn, role: t.t === 'p' ? 'particella o forma grammaticale' : 'espressione'};
        const alt = (IDX.get(t.s) || []).filter(x => x.w && x.w !== e.w).slice(0, 2).map(x => ({w: x.w, l: x.l}));
        return {s: t.s, t: 'w', r: e.r, w: e.w, l: e.l, g: e.w.g, role: ROLE[e.w.c] || 'nome o avverbio', alt};
      }
      return {s: t.s, t: t.t};
    });
  }
  // furigana: [testo, lettura?]
  function ruby(s, r) {
    if (!r || s === r || !/[一-龯々〆ヶ]/.test(s)) return [[s]];
    const parts = s.match(/[一-龯々〆ヶ]+|[^一-龯々〆ヶ]+/g); let re = '^'; for (const p of parts) re += isKanji(p[0]) ? '(.+?)' : '(' + toHira(p).replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + ')';
    const m = toHira(r).match(new RegExp(re + '$')); if (!m) return [[s, r]];
    return parts.map((p, i) => isKanji(p[0]) ? [p, m[i + 1]] : [p]);
  }

  // regole di grammatica presenti nella frase
  const RP = {は:'wa',が:'ga',を:'wo',に:'ni',で:'de',の:'no',も:'mo',です:'desu',だ:'desu',よ:'yone',ね:'yone',ぞ:'yone',から:'kara',ので:'kara',こと:'koto'}, RX = new Set([...Object.values(RP), 'to', 'potential', 'passive', 'causative']);
  function rules(text, toks, G) {
    const by = id => G.find(g => g.id === id), out = G.filter(g => !RX.has(g.id) && new RegExp(g.re).test(text));
    for (const t of toks) if (t.t === 'p' && RP[t.s] && !out.some(g => g.id === RP[t.s])) out.push(by(RP[t.s]));
    for (const [re, id] of [[/^potenziale/, 'potential'], [/^passivo/, 'passive'], [/^causativo/, 'causative']]) if (toks.some(t => re.test(t.l || ''))) out.unshift(by(id));
    return out;
  }

  // ---------- FSRS-5 (pesi predefiniti, ritenzione 90%) ----------
  const P = [.40255,1.18385,3.173,15.69105,7.1949,.5345,1.4604,.0046,1.54575,.1192,1.01925,1.9395,.11,.29605,2.2698,.2315,2.9898,.51655,.6621];
  const DAY = 864e5, clamp = (x, a, b) => Math.min(b, Math.max(a, x));
  const recall = (days, S) => Math.pow(1 + 19 / 81 * days / S, -.5);
  const d0 = g => clamp(P[4] - Math.exp(P[5] * (g - 1)) + 1, 1, 10);
  // carta: {s stabilità, d difficoltà, t ultimo ripasso, u scadenza, n ripassi, x errori}; voto 1..4
  function rate(card, g, now = Date.now()) {
    const c = card ? {...card} : null; let S, D;
    if (!c) { S = P[g - 1]; D = d0(g); }
    else {
      const el = Math.max(0, (now - c.t) / DAY), R = recall(el, c.s);
      D = clamp(P[7] * d0(4) + (1 - P[7]) * (c.d + (-P[6] * (g - 3)) * (10 - c.d) / 9), 1, 10);
      if (el < .5) S = g === 1 ? Math.min(c.s, P[11] * .5) : c.s * Math.max(g >= 3 ? 1 : 0, Math.exp(P[17] * (g - 3 + P[18]))); 
      else if (g === 1) S = Math.min(c.s, P[11] * Math.pow(c.d, -P[12]) * (Math.pow(c.s + 1, P[13]) - 1) * Math.exp(P[14] * (1 - R)));
      else S = c.s * (1 + Math.exp(P[8]) * (11 - c.d) * Math.pow(c.s, -P[9]) * (Math.exp(P[10] * (1 - R)) - 1) * (g === 2 ? P[15] : 1) * (g === 4 ? P[16] : 1));
      if (el < .5) S = Math.min(S, Math.max(c.s, 4)); // ripetere più volte nello stesso giorno non dimostra memoria a lungo termine
    }
    S = clamp(S, .1, 365);
    const iv = g === 1 ? 0 : Math.max(1, Math.round(S));
    return {s: +S.toFixed(3), d: +D.toFixed(3), t: now, u: g === 1 ? now + 6e5 : startOfDay(now) + iv * DAY + 4 * 36e5, n: (c?.n || 0) + 1, x: (c?.x || 0) + (g === 1 ? 1 : 0)};
  }
  function startOfDay(t) { const d = new Date(t); d.setHours(0, 0, 0, 0); return d.getTime(); }
  const KNOWN = 7; // «la sai» = memoria stimata stabile per almeno 7 giorni
  return {rules, HIRA, toHira, toKata, romaji, kanaFromRomaji, conj, build, analyze, ruby, rate, recall, KNOWN, DAY, startOfDay, ROLE, isKana};
})();
if (typeof module !== 'undefined') module.exports = Core;
