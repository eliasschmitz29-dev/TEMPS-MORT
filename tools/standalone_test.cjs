// Ouvre un build en file:// (double-clic sur index.html) dans Chromium et vérifie qu'il démarre.
// Usage : NODE_PATH=$(npm root -g) node tools/standalone_test.cjs build/standalone
const { chromium } = require('playwright');
const path = require('path');
const DIR = path.resolve(process.argv[2] || 'build/standalone');
const READY = 'TEMPS_MORT_LEVEL_READY';

(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  const errors = [], lines = [];
  page.on('console', (m) => { lines.push(m.text()); if (m.type() === 'error' || m.type() === 'warning') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push('uncaught: ' + e.message));
  const url = 'file://' + path.join(DIR, 'index.html');
  const t0 = Date.now();
  await page.goto(url);
  let ok = true;
  try {
    await page.waitForFunction((r) => window.__tmLines && window.__tmLines.some((l) => l.includes(r)), READY, { timeout: 1 }).catch(() => {});
    const deadline = Date.now() + 60000;
    while (!lines.some((l) => l.includes(READY)) && Date.now() < deadline) await page.waitForTimeout(250);
    if (!lines.some((l) => l.includes(READY))) throw new Error('niveau jamais prêt');
    console.log(`✓ Niveau prêt en file:// : ${Date.now() - t0} ms`);
    await page.waitForTimeout(1500);
    await page.screenshot({ path: path.join(path.dirname(DIR), 'standalone_start.png') });
    await page.mouse.click(640, 360);
    await page.waitForTimeout(1500);
    await page.screenshot({ path: path.join(path.dirname(DIR), 'standalone_play.png') });
  } catch (e) { ok = false; console.log('✗ ' + e.message); }
  // « GL Driver Message » : avertissements de performance du rendu logiciel SwiftShader, pas du jeu.
  const real = errors.filter((e) => !/pointer lock|requestPointerLock|Pointer Lock|GL Driver Message/i.test(e));
  if (real.length) { ok = false; console.log('✗ Console :\n  ' + real.slice(0, 8).join('\n  ')); } else console.log('✓ Aucune erreur console');
  console.log(ok ? 'TEST FILE:// : OK' : 'TEST FILE:// : ÉCHEC');
  await browser.close();
  process.exit(ok ? 0 : 1);
})();
