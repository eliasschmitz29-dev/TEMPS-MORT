// Test de bout en bout de l'export web (phase 1+).
//
// Sert build/web via un serveur statique SANS en-têtes COOP/COEP (comme itch.io
// ou GitHub Pages), ouvre le jeu dans Chromium (WebGL 2) et vérifie :
//  1. le niveau démarre (ligne repère), aucune erreur ni avertissement console ;
//  2. écran de départ « Cliquer pour jouer » en mode normal (capture d'écran) ;
//  3. en mode banc d'essai (?bench=1) : la mécanique du temps EN VRAI dans le
//     navigateur. Immobile → temps figé ; touche W (Z en AZERTY, même touche
//     physique) maintenue → temps ~1 ; relâchée → temps re-figé ;
//  4. R → redémarrage mesuré (budget < 500 ms) ;
//  5. statistiques de rendu (FPS, draw calls, primitives).
// Captures dans build/ : smoke_start.png, smoke_frozen.png, smoke_moving.png.
//
// ⚠ Les FPS mesurés ici utilisent SwiftShader (rendu logiciel, sans GPU) : ce
// sont des valeurs pessimistes, pas celles d'un portable avec iGPU.
//
// Usage : node tools/web_smoke_test.cjs [dossier_build]
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const BUILD_DIR = path.resolve(process.argv[2] || 'build/web');
const OUT_DIR = path.join(BUILD_DIR, '..');
const READY = 'TEMPS_MORT_LEVEL_READY';
const MIME = {
  '.html': 'text/html', '.js': 'application/javascript', '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream', '.png': 'image/png', '.svg': 'image/svg+xml',
};
// Messages bénins du navigateur headless, sans rapport avec le jeu.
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

async function openGame(browser, url) {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  const state = { errors: [], logs: [], stats: [], restarts: [], ready: false };
  page.on('console', (msg) => {
    const text = msg.text();
    state.logs.push(`[${msg.type()}] ${text}`);
    if (text.includes(READY)) state.ready = true;
    const stat = text.match(/TM_STAT fps=([\d.]+) draw=(\d+) prims=(\d+) phys=(\d+) scale=([\d.]+)/);
    if (stat) state.stats.push({ fps: +stat[1], draw: +stat[2], prims: +stat[3], phys: +stat[4], scale: +stat[5] });
    const restart = text.match(/TM_RESTART ms=([\d.]+)/);
    if (restart) state.restarts.push(+restart[1]);
    if ((msg.type() === 'error' || msg.type() === 'warning') && !IGNORED.some((r) => r.test(text))) {
      state.errors.push(`[${msg.type()}] ${text}`);
    }
  });
  page.on('pageerror', (err) => state.errors.push(`[pageerror] ${err.message}`));
  const t0 = Date.now();
  await page.goto(url);
  while (!state.ready && Date.now() - t0 < 30000) await page.waitForTimeout(100);
  state.bootMs = Date.now() - t0;
  return { page, state };
}

// Attend la prochaine ligne TM_STAT (une par seconde réelle) et la renvoie.
async function nextStat(page, state, timeoutMs = 4000) {
  const n = state.stats.length;
  const t0 = Date.now();
  while (state.stats.length === n && Date.now() - t0 < timeoutMs) await page.waitForTimeout(50);
  return state.stats[state.stats.length - 1];
}

(async () => {
  const server = await serve(BUILD_DIR);
  const base = `http://127.0.0.1:${server.address().port}/index.html`;
  const browser = await chromium.launch({
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
  });
  const checks = [];
  const check = (name, ok, detail) => { checks.push({ name, ok, detail }); };

  // --- 1 & 2 : mode normal, écran de départ ---------------------------------
  const normal = await openGame(browser, base);
  check('Niveau prêt (mode normal)', normal.state.ready, `${normal.state.bootMs} ms`);
  await normal.page.waitForTimeout(1500);
  await normal.page.screenshot({ path: path.join(OUT_DIR, 'smoke_start.png') });
  const webgl2 = await normal.page.evaluate(() => !!document.createElement('canvas').getContext('webgl2'));
  check('WebGL 2 disponible', webgl2, '');
  await normal.page.close();

  // --- 3 : mécanique du temps dans le navigateur ------------------------------
  const bench = await openGame(browser, `${base}?bench=1`);
  check('Niveau prêt (banc d\'essai)', bench.state.ready, `${bench.state.bootMs} ms`);
  const { page } = bench;
  await page.click('canvas'); // focus clavier
  await nextStat(page, bench.state);
  await nextStat(page, bench.state);
  const frozen = await nextStat(page, bench.state);
  await page.screenshot({ path: path.join(OUT_DIR, 'smoke_frozen.png') });
  check('Immobile → temps figé (≈ 0,03)', frozen && frozen.scale < 0.05, frozen ? `×${frozen.scale}` : 'aucune mesure');

  await page.keyboard.down('KeyW'); // touche physique : Z en AZERTY
  await nextStat(page, bench.state);
  const moving = await nextStat(page, bench.state);
  await page.screenshot({ path: path.join(OUT_DIR, 'smoke_moving.png') });
  await page.keyboard.up('KeyW');
  check('Touche W/Z maintenue → temps ≈ 1', moving && moving.scale > 0.9, moving ? `×${moving.scale}` : 'aucune mesure');

  await nextStat(page, bench.state);
  const refrozen = await nextStat(page, bench.state);
  check('Relâchée → temps re-figé', refrozen && refrozen.scale < 0.05, refrozen ? `×${refrozen.scale}` : 'aucune mesure');

  // --- 4 : redémarrage ----------------------------------------------------------
  for (let i = 0; i < 3; i++) {
    await page.keyboard.press('KeyR');
    await page.waitForTimeout(800);
  }
  const worstRestart = bench.state.restarts.length ? Math.max(...bench.state.restarts) : NaN;
  check('Redémarrage < 500 ms (3 essais)', bench.state.restarts.length === 3 && worstRestart < 500,
    bench.state.restarts.map((m) => `${m.toFixed(1)} ms`).join(', '));

  // --- 5 : statistiques -----------------------------------------------------------
  await nextStat(page, bench.state);
  const stats = bench.state.stats.slice(-4);
  const avg = (k) => stats.reduce((a, s) => a + s[k], 0) / Math.max(stats.length, 1);
  const allErrors = [...normal.state.errors, ...bench.state.errors];
  check('Aucune erreur / aucun avertissement console', allErrors.length === 0, allErrors.slice(0, 5).join(' | '));
  await page.close();
  await browser.close();
  server.close();

  console.log('');
  for (const c of checks) console.log(`${c.ok ? '✓' : '✗'} ${c.name}${c.detail ? ' : ' + c.detail : ''}`);
  console.log(`  Rendu (SwiftShader, logiciel) : ~${avg('fps').toFixed(0)} FPS, ${avg('draw').toFixed(0)} draw calls, ${avg('prims').toFixed(0)} primitives, ${avg('phys').toFixed(0)} objets physiques actifs`);
  const ok = checks.every((c) => c.ok);
  if (!ok) { console.log('--- console (fin) ---'); bench.state.logs.slice(-30).forEach((l) => console.log(l)); }
  console.log(ok ? 'TEST NAVIGATEUR : OK' : 'TEST NAVIGATEUR : ÉCHEC');
  process.exit(ok ? 0 : 1);
})().catch((e) => { console.error(e); process.exit(2); });
