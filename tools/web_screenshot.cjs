// Capture rapide du jeu exporté (mode banc d'essai), pour itérer sur le rendu.
// Usage : node tools/web_screenshot.cjs sortie.png [attente_ms]
'use strict';
const http = require('http'); const fs = require('fs'); const path = require('path');
const { chromium } = require('playwright');
const out = path.resolve(process.argv[2] || 'build/shot.png'); const wait = Number(process.argv[3] || 3000);
const dir = path.resolve('build/web');
const server = http.createServer((q, r) => { const f = path.join(dir, new URL(q.url, 'http://x').pathname.replace(/^\/$/, '/index.html'));
  if (!fs.existsSync(f)) { r.writeHead(404); return r.end(); }
  r.writeHead(200, { 'Content-Type': { '.html': 'text/html', '.js': 'application/javascript', '.wasm': 'application/wasm' }[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(r); }).listen(0, async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  p.on('console', (m) => { if (m.type() === 'error') console.log('ERR', m.text()); });
  await p.goto(`http://127.0.0.1:${server.address().port}/index.html?bench=1`);
  await p.waitForTimeout(wait); await p.screenshot({ path: out }); await b.close(); server.close(); console.log(out);
});
