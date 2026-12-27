// Aggiorna web/versione.json e la versione in web/sw.js. Con --controlla verifica soltanto.
// "api" va aumentato (insieme a Content.api in ios/App/Content.swift) solo se i file richiedono un'app nuova.
const fs = require('fs'), path = require('path'), C = require('crypto'), D = path.join(__dirname, '../web/'), API = 1;
const F = ['index.html', 'style.css', 'core.js', 'app.js', 'live.js', 'words.json', 'grammar.json'], sha = b => C.createHash('sha256').update(b).digest('hex');
const files = Object.fromEntries(F.map(f => [f, sha(fs.readFileSync(D + f))])), v = sha(JSON.stringify(files)).slice(0, 8);
const old = fs.existsSync(D + 'versione.json') ? JSON.parse(fs.readFileSync(D + 'versione.json')) : {}, same = JSON.stringify(old.files) === JSON.stringify(files) && old.api === API;
const sw = fs.readFileSync(D + 'sw.js', 'utf8'), sw2 = sw.replace(/nihongo-[0-9a-f]{8}/, 'nihongo-' + v);
if (process.argv.includes('--controlla')) { if (!same || sw !== sw2) { console.error('Esegui: node tools/versione.js'); process.exit(1); } console.log('versione', old.n, 'coerente'); }
else { fs.writeFileSync(D + 'sw.js', sw2); if (!same) fs.writeFileSync(D + 'versione.json', JSON.stringify({n: Math.floor(Date.now() / 1000), api: API, files}, null, 1) + '\n'); console.log(same ? 'nessun cambiamento' : 'nuova versione'); }
