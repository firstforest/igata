import fs from 'node:fs'; import { spawn } from 'node:child_process';
const { dev, Project } = await import('../tools/dev.mjs');
const T0 = performance.now(), at = () => Math.round(performance.now() - T0);
for (const k of ['refresh', 'refine', 'settle']) { const f = Project.prototype[k]; Project.prototype[k] = async function () { const a = at(); try { const r = await f.call(this); console.log(`LOG ${k} ${a}-${at()} ${r === null ? 'null' : r?.ok === false ? 'NG ' + JSON.stringify(r.notes).slice(0, 160) : 'ok'}`); return r; } catch (e) { console.log(`LOG ${k} ${a}-${at()} throw ${String(e).slice(0, 200)}`); throw e; } }; }
let got; const d = await dev({ game: 'mure', port: 0, log() {}, onPainted: p => got?.(p) });
const b = spawn('C:/Program Files/Google/Chrome/Application/chrome.exe', ['--headless=new', '--no-first-run', '--enable-unsafe-swiftshader', `--user-data-dir=${process.env.RUNNER_TEMP}/p${process.pid}`, `http://localhost:${d.port}/`], { stdio: 'ignore' });
const wait = ms => new Promise(o => setTimeout(o, ms)); await wait(8000);
async function edit(f, a, to, n) {
  const p = `games/mure/Game/${f}`, src = fs.readFileSync(p, 'utf8'); if (!src.includes(a)) throw new Error('missing'); const t = [];
  for (let i = 0; i < n; i++) { const q = new Promise((o, x) => { got = o; setTimeout(() => o({ total: NaN }), 15000); }); console.log('LOG save', at()); fs.writeFileSync(p, src.replace(a, to(i))); t.push(Math.round((await q).total)); await wait([3000, 60, 300, 120, 1200, 20][i % 4]); }
  fs.writeFileSync(p, src); await wait(3000); return t;
}
let code = 0;
try { console.log('RESULT look', (await edit('Look.lean', '"ちからつきた"', i => `"ちから${i}"`, 12)).join(' ')); console.log('RESULT rule', (await edit('Settle.lean', 'd < 18', i => `d < ${30 + i}`, 8)).join(' ')); } catch (e) { console.log('RESULT', String(e)); code = 1; }
b.kill(); d.stop(); setTimeout(() => process.exit(code), 300);
