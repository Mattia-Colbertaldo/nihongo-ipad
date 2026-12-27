const fs=require('fs'),A=require('assert'),C=require('../web/core.js'),L=require('../web/live.js');const f=n=>fs.readFileSync(__dirname+'/../web/'+n,'utf8');
L.init(f('words.json'),f('grammar.json'),C);L.setKnown('{"5-65":"k"}');
const h=(t,y=.85,x=.3,H=.05)=>({t,x,y,w:.4,h:H}),v=(t,x,W=.03)=>({t,x,y:.1,w:W,h:.5}),p=(...l)=>{const r=L.push(JSON.stringify(l));return r&&JSON.parse(r)};
let r=p(h('絶対に諦めない!'));A.equal(r.jp,'絶対に諦めない！');A.equal(r.id,1);A(r.words.some(w=>w.w==='諦める'&&/negativo/.test(w.l)));A(r.rules.some(g=>/Negativo/.test(g.t)));console.log(JSON.stringify(r).slice(0,420));
A.equal(p(h('絶対に諦めない！')),'');                                   // stessa battuta
A.equal(p(),'');                                                         // schermo vuoto: la scheda resta
A.equal(p(h('絶対に諦めない！',.1),h('諦める あきらめる · arrendersi',.2)),''); // rilegge la finestrella
r=p(h('絶対に',.1),h('諦めない！',.14),h('早く逃げろ！'));A.equal(r.jp,'早く逃げろ！');A.equal(r.id,2); // finestrella + battuta nuova
r=p(v('何を見てるの',.9),v('お前',.86));A.equal(r.jp,'何を見てるの お前');A.equal(r.id,3);          // verticale: destra → sinistra
r=p(h('お前はもう',.8),h('まえ',.77,.3,.018),h('死んでいる',.87));A.equal(r.jp,'お前はもう 死んでいる'); // furigana scartati
r=p(h('（ルフィ）海賊王に'));A.equal(r.jp,'海賊王に');const id=r.id;r=p(h('(ルフィ) 海賊王に俺はなる！'));A.equal(r.id,id);A.equal(r.up,true);A.equal(r.jp,'海賊王に俺はなる！');
A.equal(p(h('Audio e sottotitoli'),h('12:45'),h('♪')),'');A.equal(p({t:'エピソード Successivo',x:0,y:.9,w:.2,h:.05}),'');
r=p(h('何！？'));A.equal(r.jp,'何！？');
for(const t of['行かなきゃ！','日本語が話せるようになりたいです。'])console.log(JSON.parse(L.card(t)).rules.map(x=>x.t).join(' | '),'·',JSON.parse(L.card(t)).rom);
let t0=Date.now();for(let i=0;i<200;i++)L.card('昨日友達と映画を見に行きました。');console.log('ms per scheda',(Date.now()-t0)/200);
// finestrella: eventi → istruzioni
L.reset();const e=(t,d)=>JSON.parse(L.event(t,JSON.stringify(d===undefined?null:d))),txt=s=>JSON.stringify(s.items);
r=e('start',{roma:true,area:'destra',furi:'boh'});A.equal(r.scene.items.length,1);A.equal(r.read.rects.length,1);A.equal(r.options.find(o=>o.id==='roma').on,true);A.equal(r.options.find(o=>o.id==='furi').on,true);
r=e('lines',[h('絶対に諦めない！')]);A.equal(r.translate,'絶対に諦めない！');A(/zettai/.test(txt(r.scene)));A.deepEqual(e('lines',[h('絶対に諦めない！')]),{});
r=e('translated',{jp:'絶対に諦めない！',it:'Non mi arrenderò mai!'});A(/arrenderò/.test(txt(r.scene)));A.equal(r.lines[0].it,'Non mi arrenderò mai!');
r=e('play',false);A.equal(r.save.it,'Non mi arrenderò mai!');A(/1\/1/.test(txt(r.scene))&&/Negativo/.test(txt(r.scene)));
r=e('lines',[h('早く逃げろ！')]);A.equal(r.scene,undefined,'in pausa la spiegazione non cambia');A.equal(r.lines.length,2);
r=e('skip',1);A.equal(r.pause,true);A(/2\/2/.test(txt(r.scene)));r=e('play',true);A(/逃/.test(txt(r.scene)));
e('front',true);A.deepEqual(e('lines',[h('猫が好きです。')]),{});e('front',false);A(e('lines',[h('猫が好きです。')]).scene);
r=e('option',{id:'words',value:'false'});A.equal(JSON.parse(r.store).words,false);r=e('option',{id:'area',value:'auto'});A.equal(r.read.rects.length,2);
A.equal(e('demo').lines[0].it,'Voglio arrivare a parlare giapponese.');
console.log('live OK');
