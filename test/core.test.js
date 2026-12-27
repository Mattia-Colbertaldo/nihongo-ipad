const fs=require('fs'),C=require('../web/core.js');const W=JSON.parse(fs.readFileSync(__dirname+'/../web/words.json')),G=JSON.parse(fs.readFileSync(__dirname+'/../web/grammar.json'));
let t=Date.now();console.log('forme',C.build(W),Date.now()-t+'ms');
const S=['俺は海賊王になる！','何を見てるの？','絶対に諦めない！','昨日友達と映画を見に行きました。','ここで泣いちゃだめ。','お前はもう死んでいる。','助けてくれてありがとう。','この剣は重くて使いにくい。','早く逃げろ！','行かなきゃ！','日本語が話せるようになりたいです。','誰も俺を止められない。','明日学校で会おう。','あの人は誰ですか。','雨が降ったら、家にいる。','母に怒られた。','すごくおいしかった！','何が起きたのか分からない。','大丈夫、私が守るから。','静かにしてください。','薬を飲まなければならない。','彼女のことが好きなんだ。','全部食べちゃった。','ちょっと待って！','五時に駅の前で待ってるね','仲間を信じるんだ','ふざけるな！','命を懸けて戦う','五時二十分に来てください','三人います','いらっしゃいませ、何名様ですか','俺がやったんじゃない','そんなことないよ','もう大丈夫だよ、心配しないで','うるさい、黙れ！','すげえな、お前','この本は私のです','あなたのことを忘れない','ここはどこだ？','また明日ね','行ってきます','時間がない','いい天気ですね','お母さんはどこにいますか'];
for(const s of S)console.log(C.analyze(s).map(k=>k.s+(k.t==='u'?'<?>':k.w?`{${k.w.w}${k.l?':'+k.l:''}}`:'')).join(' | '));
// round-trip checks
const A=require('assert');A.equal(C.kanaFromRomaji('nani o shite iru no?'),'なにをしているの？');A.equal(C.kanaFromRomaji('chotto matte'),'ちょっとまって');A.equal(C.kanaFromRomaji('konnichiwa'),'こんにちわ');A.equal(C.romaji('がっこう'),'gakkou');A.equal(C.romaji('コーヒー'),'koohii');A.equal(C.romaji('ちょっと'),'chotto');
A.deepEqual(C.ruby('食べた','たべた'),[['食','た'],['べた']]);A.deepEqual(C.ruby('待ってる','まってる'),[['待','ま'],['ってる']]);
const want={'飲む5':['飲んだ','飲まない','飲める','飲もう','飲め','飲まれる','飲んじゃった'],'買う5':['買わない','買って','買おう','買いたい'],'行く5iku':['行った','行って','行かなきゃ'],'食べる1':['食べた','食べられる','食べろ','食べさせる','食べちゃった'],'勉強するS':['勉強しない','勉強しよう','勉強できる'],'高いi':['高くない','高かった'],'いいii':['よかった','よくない','よければ']};
for(const[k,v]of Object.entries(want)){const m=k.match(/^(.*?)([0-9a-zA-Z]+)$/),f=C.conj(m[1],m[2]).map(x=>x[0]);for(const x of v)A(f.includes(x),k+x)}
A(!C.conj('ある','5a').some(x=>/あら/.test(x[0]) ),'あらない '+C.conj('ある','5a').filter(x=>/あら/.test(x[0])));
// SRS
let now=C.startOfDay(Date.now())+9*36e5,c=C.rate(null,3,now),log=[c.s];for(let i=0;i<5;i++){now=c.u;c=C.rate(c,3,now);log.push(c.s)}console.log('stabilità con «bene»',log);A(log.every((x,i)=>!i||x>log[i-1]));
let e=C.rate(null,1,now),e2=e;for(let i=0;i<8;i++)e2=C.rate(e2,3,now+i*6e4);A(e2.s<C.KNOWN,'stesso giorno '+e2.s);const l=C.rate(c,1,c.u);A(l.s<c.s);
for(const g of G){const re=new RegExp(g.re);for(const x of g.x){const p=x[0].replace(/\[.*?\]/g,'');if(!re.test(p))console.log('regex non trova',g.id,p)}}
console.log('OK');
