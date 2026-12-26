import { spawn, execFile, execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline';

export const root = path.resolve(import.meta.dirname, '..');
const at = (...p) => path.join(root, ...p);
const work = at('.igata'), lib = path.join(work, 'lib'), gen = path.join(work, 'gen'), obj = path.join(work, 'obj');
const runs = path.join(work, 'run'), mine = path.join(runs, String(process.pid));
const alive = pid => { try { process.kill(pid, 0); return true; } catch (e) { return e.code === 'EPERM'; } };
const exe = process.platform === 'win32' ? '.exe' : '';

export function findLean() {
  if (process.env.IGATA_LEAN) return process.env.IGATA_LEAN;
  try { return execFileSync('lean', ['--print-prefix'], { cwd: root, encoding: 'utf8' }).trim(); }
  catch { console.error('Leanが見つかりません。README.mdの「始め方」を見てください。'); process.exit(1); }
}
const lean = findLean();
const tool = n => path.join(lean, 'bin', n + exe);
const leanEnv = { ...process.env, LEAN_PATH: lib };

const afterExit = (child, use) => child.pid === undefined || child.exitCode !== null || child.signalCode !== null ? use() : child.once('exit', use);
const run = (cmd, args, opt = {}) => new Promise((ok, no) => {
  const child = execFile(cmd, args, { cwd: root, maxBuffer: 1 << 26, ...opt }, (e, out, err) =>
    afterExit(child, () => e ? no(new Error((err || '') + (out || '') || String(e))) : ok(out)));
});
const mtime = f => { try { return fs.statSync(f).mtimeMs; } catch { return 0; } };

const portableFlags = ['--target=wasm32-unknown-emscripten', '-fPIC', '-DNDEBUG', '-w', '-mbulk-memory', '-nostdinc', '-fvisibility=default', '-ffp-contract=off',
  '-isystem', at('runtime/include'), '-isystem', at('runtime/include/libc'), '-isystem', path.join(lean, 'include', 'clang')];
const levels = { quick: '-O0', good: '-O1' };
const objects = level => path.join(obj, level), header = level => path.join(objects(level), 'lean.pch');
const compile = (name, level, { dir = obj, c = path.join(gen, name + '.c'), signal } = {}) => run(tool('clang'), [...portableFlags, levels[level], '-include-pch', header(level), '-c', c, '-o', path.join(dir, level, name + '.o')], { signal });
const running = new Set();
function track(job) { const done = () => running.delete(job); running.add(job); job.then(done, done); return job; }
const compileGame = (name, level, signal) => track(compile(name, level, { dir: mine, c: path.join(mine, name + '.c'), signal }));

function precomputeFloatLiterals(dir, name) {
  const f = path.join(dir, name + '.c'), src = fs.readFileSync(f, 'utf8'), known = new Map();
  for (const [, v, n, b] of src.matchAll(/^(v_\w+) = (?:lean_unsigned_to_nat\((\d+)u\)|([01]));$/gm)) known.set(v, known.has(v) && known.get(v) !== (n ?? b) ? null : n ?? b);
  const out = src.replace(/^(v_\w+ = )l_Float_ofScientific\((v_\w+), (v_\w+), (v_\w+)\);$/gm, (all, to, m, s, e) => {
    const [a, b, c] = [m, s, e].map(v => known.get(v)); return a == null || c == null ? all : `${to}${b === '1' ? `${a}e-${c}` : b === '0' ? `${a}e${c}` : `${s} ? ${a}e-${c} : ${a}e${c}`};`;
  });
  if (out !== src) fs.writeFileSync(f, out);
}

const runtimeParts = ['Igata.Basic', 'Igata.Traits', 'Igata.Crowd', 'Igata.Grid', 'Igata.Draw', 'Igata.Ui', 'Igata.Sound', 'Igata.Test', 'Igata.Knob', 'Igata'];
const engineParts = ['Igata.Basic', 'Igata.Trait', 'Igata.Traits', 'Igata.Crowd', 'Igata.Grid', 'Igata.Draw', 'Igata.Ui', 'Igata.Sound', 'Igata.Test', 'Igata.Model', 'Igata.Knob', 'Igata.Tuning', 'Igata'];
const file = m => m.replaceAll('.', '/');

export async function buildEngine(log = () => {}) {
  fs.mkdirSync(work, { recursive: true }); const lock = path.join(work, 'lock');
  for (;;) {
    try { fs.writeFileSync(lock, String(process.pid), { flag: 'wx' }); break; } catch (e) { if (e.code !== 'EEXIST') throw e; }
    let pid = NaN; try { pid = parseInt(fs.readFileSync(lock, 'utf8')); } catch { }
    if (pid && !alive(pid)) fs.rmSync(lock, { force: true }); else await new Promise(ok => setTimeout(ok, 100));
  }
  try { await buildParts(log); } finally { fs.rmSync(lock, { force: true }); }
}
async function buildParts(log) {
  for (const d of [path.join(lib, 'Igata'), gen, objects('quick'), objects('good')]) fs.mkdirSync(d, { recursive: true });
  const stampFile = path.join(work, 'toolchain.txt'), stamp = `${lean}\n${root}`;
  const fresh = fs.existsSync(stampFile) && fs.readFileSync(stampFile, 'utf8') === stamp;
  await Promise.all(Object.keys(levels).filter(l => !fresh || mtime(at('runtime/include/lean/lean.h')) > mtime(header(l)))
    .map(l => run(tool('clang'), [...portableFlags, levels[l], '-x', 'c-header', at('runtime/include/lean/lean.h'), '-o', header(l)])));
  let dirty = !fresh;
  for (const m of engineParts) {
    const src = at(file(m) + '.lean'), olean = path.join(lib, file(m) + '.olean');
    if (dirty || mtime(src) > mtime(olean)) {
      dirty = true; log(`エンジンを準備しています: ${m}`);
      const t = await run(tool('lean'), ['-o', olean, '-i', path.join(lib, file(m) + '.ilean'), '-c', path.join(gen, m + '.c'), src], { env: leanEnv });
      if (t.trim()) log(t.trim());
      precomputeFloatLiterals(gen, m);
    }
  }
  const inside = path.join(lib, 'Inside.olean');
  if (dirty || mtime(at('tools/Inside.lean')) > mtime(inside)) await run(tool('lean'), ['-o', inside, at('tools/Inside.lean')], { env: leanEnv });
  const stale = runtimeParts.filter(m => dirty || mtime(path.join(gen, m + '.c')) > mtime(path.join(objects('good'), m + '.o')));
  await Promise.all(stale.map(m => compile(m, 'good')));
  if (dirty || mtime(at('runtime/glue.c')) > mtime(path.join(objects('good'), 'glue.o'))) await compile('glue', 'good', { c: at('runtime/glue.c') });
  fs.writeFileSync(stampFile, stamp);
}

function letPartsShareConstants(dir, name) {
  const f = path.join(dir, name + '.c');
  fs.writeFileSync(f, fs.readFileSync(f, 'utf8').replace(/^(LEAN_EXPORT|extern) const /gm, '$1 '));
}

export class Compiler {
  constructor(game, extra = []) { this.game = game; this.extra = extra; }
  #lean; #replies = []; #stale = new Set(); #builds = 0; #dead = null; #serial = 0; #layout = { names: [], object: null }; #layouts = 0; #linked = false; #rough = new Set(); #refining = Promise.resolve(); #stop = null; #building = false;
  async start() {
    for (const l of Object.keys(levels)) fs.mkdirSync(path.join(mine, l), { recursive: true });
    for (const d of fs.readdirSync(runs)) if (!alive(+d)) fs.rmSync(path.join(runs, d), { recursive: true, force: true });
    process.on('exit', () => { try { fs.rmSync(mine, { recursive: true, force: true }); } catch { } });
    this.#lean = spawn(tool('lean'), ['--run', at('tools/Serve.lean'), ...this.extra], { cwd: this.game, env: leanEnv, stdio: ['pipe', 'pipe', 'pipe'] });
    let err = ''; this.#lean.stderr.on('data', d => { err = (err + d).slice(-4000); process.stderr.write(d); });
    readline.createInterface({ input: this.#lean.stdout }).on('line', l => this.#replies.shift()?.ok(l));
    this.#lean.on('exit', c => { this.#dead = new Error(`Leanが終了しました(${c})\n${err}`); for (const f of this.#replies.splice(0)) f.no(this.#dead); });
    await new Promise((ok, no) => this.#replies.push({ ok, no }));
  }
  #ask(line) {
    if (this.#dead) return Promise.reject(this.#dead);
    return new Promise((ok, no) => { this.#replies.push({ ok, no }); this.#lean.stdin.write(line + '\n'); });
  }
  stop() { this.#lean?.kill(); }

  async #check(how) {
    const r = JSON.parse(await this.#ask(`${how} ${path.relative(this.game, mine).replaceAll('\\', '/')}`));
    for (const n of r.notes ?? []) if (n.file) n.file = path.relative(root, path.join(this.game, n.file)).replaceAll('\\', '/');
    for (const m of r.changed ?? []) { precomputeFloatLiterals(mine, m); letPartsShareConstants(mine, m); this.#stale.add(m); }
    return r;
  }

  check() { return this.#check('build'); }
  settled() { return this.#check('settle'); }
  afresh() { return this.#check('afresh'); }

  async build() { this.#building = true; try { return await this.#rebuild(); } finally { this.#building = false; } }
  async #rebuild() {
    this.#stop?.abort(); this.#builds++;
    const t0 = performance.now(); await Promise.allSettled(running);
    const r = await this.#check('build');
    const t1 = performance.now();
    if (!r.ok) return { ...r, times: { check: t1 - t0 } };
    const todo = r.order.filter(m => this.#stale.has(m)), jobs = todo.map(m => compileGame(m, 'quick')); for (const m of todo) this.#rough.add(m);
    const [layout] = await Promise.all([this.#arrange(r.order), ...jobs]); todo.forEach(m => this.#stale.delete(m)); this.#layout = layout;
    const t2 = performance.now(), wasm = await this.#link(this.#rough), t3 = performance.now();
    return { ...r, wasm, times: { check: t1 - t0, clang: t2 - t1, link: t3 - t2 } };
  }

  async #arrange(names) {
    if (names.join(' ') === this.#layout.names.join(' ')) return this.#layout;
    const inits = ['Igata', ...names].map(m => 'initialize_' + m.replaceAll('_', '__').replaceAll('.', '_')), object = `modules${++this.#layouts}`;
    fs.writeFileSync(path.join(mine, `${object}.c`), inits.map(f => `extern lean_object *${f}(uint8_t);`).join('\n')
      + `\nvoid game_modules(void) {\n${inits.map(f => `  lean_dec(${f}(1));`).join('\n')}\n}\n`);
    await compileGame(object, 'good');
    return { names, object };
  }

  async settle() {
    if (this.#building) return null;
    const at = this.#builds, r = await this.#check('settle');
    if (r.stopped || at !== this.#builds || !r.ok) return r.ok === false && at === this.#builds ? r : null;
    const { signal } = this.#stop = new AbortController(), todo = r.order.filter(m => this.#stale.has(m));
    const [arranged, ...done] = await Promise.allSettled([this.#arrange(r.order), ...todo.map(m => compileGame(m, 'good', signal))]);
    if (signal.aborted || at !== this.#builds) return null;
    const bad = [arranged, ...done].find(d => d.status === 'rejected'); if (bad) throw bad.reason;
    for (const m of todo) { this.#stale.delete(m); this.#rough.delete(m); }
    if (!todo.length && arranged.value === this.#layout && this.#linked) return r;
    this.#layout = arranged.value;
    const wasm = await this.#link(this.#rough, signal); return wasm && { ...r, wasm };
  }

  async #link(rough, signal) {
    this.#linked = false; const out = path.join(mine, `game${this.#serial = 1 - this.#serial}.wasm`);
    await track(run(tool('ld.lld'), ['-flavor', 'wasm', '-shared', '--experimental-pic', '--unresolved-symbols=import-dynamic', '--no-entry', '--export-dynamic', '--strip-debug', '-o', out,
      ...['glue', ...runtimeParts].map(m => path.join(objects('good'), m + '.o')),
      ...[this.#layout.object, ...this.#layout.names].map(m => path.join(mine, rough.has(m) ? 'quick' : 'good', m + '.o'))]));
    if (signal?.aborted) return null;
    this.#linked = true; return out;
  }

  refine() {
    this.#stop?.abort(); const { signal } = this.#stop = new AbortController();
    return this.#refining = this.#refining.catch(() => { }).then(async () => {
      const todo = this.#layout.names.filter(m => this.#rough.has(m)); if (!todo.length || signal.aborted) return null;
      const done = await Promise.allSettled(todo.map(m => compileGame(m, 'good', signal)));
      if (signal.aborted) return null;
      const bad = done.find(d => d.status === 'rejected'); if (bad) throw bad.reason;
      for (const m of todo) this.#rough.delete(m);
      const wasm = await this.#link(this.#rough, signal); return wasm && { wasm };
    });
  }
}
