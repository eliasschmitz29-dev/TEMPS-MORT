// Test de fumée de l'export web (phase 0+).
//
// Sert build/web via un serveur statique SANS en-têtes COOP/COEP (comme
// itch.io / GitHub Pages), ouvre la page dans Chromium avec WebGL 2, puis
// vérifie : (1) la ligne repère du jeu apparaît dans la console,
// (2) aucune erreur console / exception de page, (3) WebGL 2 est disponible.
// Capture d'écran dans build/smoke.png.
//
// Usage : node tools/web_smoke_test.cjs [dossier_build] [timeout_ms]
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const BUILD_DIR = path.resolve(process.argv[2] || 'build/web');
const TIMEOUT_MS = Number(process.argv[3] || 30000);
const MARKER = 'TEMPS_MORT_BOOT_OK';
const MIME = {
  '.html': 'text/html', '.js': 'application/javascript', '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream', '.png': 'image/png', '.svg': 'image/svg+xml',
};
// Messages bénins connus du navigateur headless, sans rapport avec le jeu.
const IGNORED = [/GPU stall due to ReadPixels/i, /Automatic fallback to software WebGL/i];

function serve(dir) {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      const rel = decodeURIComponent(new URL(req.url, 'http://x').pathname);
      const file = path.join(dir, rel === '/' ? 'index.html' : rel);
      if (!file.startsWith(dir) || !fs.existsSync(file)) { res.writeHead(404); res.end(); return; }
      res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream' });
      fs.createReadStream(file).pipe(res);
    });
    server.listen(0, '127.0.0.1', () => resolve(server));
  });
}

(async () => {
  const server = await serve(BUILD_DIR);
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  const browser = await chromium.launch({
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
  });
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  const errors = [];
  const logs = [];
  let bootLine = null;
  page.on('console', (msg) => {
    const text = msg.text();
    logs.push(`[${msg.type()}] ${text}`);
    if (text.includes(MARKER)) bootLine = text;
    if ((msg.type() === 'error' || msg.type() === 'warning') && !IGNORED.some((r) => r.test(text))) {
      errors.push(`[${msg.type()}] ${text}`);
    }
  });
  page.on('pageerror', (err) => errors.push(`[pageerror] ${err.message}`));

  const t0 = Date.now();
  await page.goto(url);
  const webgl2 = await page.evaluate(() => !!document.createElement('canvas').getContext('webgl2'));
  while (!bootLine && Date.now() - t0 < TIMEOUT_MS) await page.waitForTimeout(100);
  const bootMs = Date.now() - t0;
  await page.waitForTimeout(1500); // laisse le temps à d'éventuelles erreurs tardives
  await page.screenshot({ path: path.join(BUILD_DIR, '..', 'smoke.png') });
  await browser.close();
  server.close();

  console.log(`WebGL2 disponible : ${webgl2}`);
  console.log(`Ligne repère : ${bootLine || 'ABSENTE'}`);
  console.log(`Démarrage jusqu'à la ligne repère : ${bootMs} ms (serveur local, Chromium headless/SwiftShader)`);
  console.log(`Erreurs/avertissements console : ${errors.length}`);
  errors.forEach((e) => console.log('  ' + e));
  const ok = webgl2 && bootLine && errors.length === 0;
  if (!ok) { console.log('--- console complète ---'); logs.forEach((l) => console.log(l)); }
  console.log(ok ? 'SMOKE TEST : OK' : 'SMOKE TEST : ÉCHEC');
  process.exit(ok ? 0 : 1);
})().catch((e) => { console.error(e); process.exit(2); });
