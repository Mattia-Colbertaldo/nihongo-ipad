const V='nihongo-1ef9096d',F=["./","style.css","core.js","app.js","live.js","words.json","grammar.json","manifest.webmanifest","icon-180.png"];
addEventListener('install',e=>e.waitUntil(caches.open(V).then(c=>c.addAll(F.map(f=>new Request(f,{cache:'reload'})))).then(()=>skipWaiting())));
addEventListener('activate',e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x.startsWith('nihongo-')&&x!==V).map(x=>caches.delete(x)))).then(()=>clients.claim())));
addEventListener('fetch',e=>{if(e.request.method!=='GET')return;const own=e.request.url.startsWith(registration.scope),font=/fonts\.(googleapis|gstatic)\.com/.test(e.request.url);if(!own&&!font)return;
e.respondWith(caches.match(e.request,{ignoreSearch:own}).then(r=>r||fetch(e.request).then(n=>{if(n.ok||n.type==='opaque'){const c=n.clone();caches.open(V).then(x=>x.put(e.request,c))}return n})))});
