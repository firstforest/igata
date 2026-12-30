import { spawn, execFile, execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline';
import { Program, patchSources, precomputeFloatLiterals } from './patch.mjs';

export const root = path.resolve(import.meta.dirname, '..');
const at = (...p) => path.join(root, ...p);
const work = at('.igata'), lib = path.join(work, 'lib'), gen = path.join(work, 'gen'), obj = path.join(work, 'obj'), made = path.join(work, 'made');
const runs = path.join(work, 'run'), ours = path.join(runs, String(process.pid)); let compilers = 0;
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
const digest = (...texts) => texts.reduce((h, t) => h.update(t).update('\0'), createHash('sha256')).digest('hex');
const mtime = f => { try { return fs.statSync(f).mtimeMs; } catch { return 0; } };

const portableFlags = ['--target=wasm32-unknown-emscripten', '-fPIC', '-DNDEBUG', '-w', '-mbulk-memory', '-nostdinc', '-fvisibility=default', '-ffp-contract=off',
  '-isystem', at('runtime/include'), '-isystem', at('runtime/include/libc'), '-isystem', path.join(lean, 'include', 'clang')];
const levels = { quick: '-O0', good: '-O1' };
const objects = level => path.join(obj, level), header = level => path.join(objects(level), 'lean.pch');
const compile = (name, level, { dir = obj, c = path.join(gen, name + '.c'), signal } = {}) => run(tool('clang'), [...portableFlags, levels[level], '-include-pch', header(level), '-c', c, '-o', path.join(dir, level, name + '.o')], { signal });

const MADE_KEPT = 2000;
const headers = fs.readdirSync(at('runtime/include'), { recursive: true }).filter(f => f.endsWith('.h')).sort().map(f => at('runtime/include', f));
class MadeBefore {
  #common = digest(lean, ...portableFlags, levels.good, ...headers.map(f => fs.readFileSync(f)));
  constructor() {
    fs.mkdirSync(made, { recursive: true }); const all = fs.readdirSync(made); if (all.length <= MADE_KEPT) return;
    const oldestFirst = all.map(f => path.join(made, f)).sort((a, b) => mtime(a) - mtime(b)); for (const f of oldestFirst.slice(0, all.length - MADE_KEPT / 2)) fs.rmSync(f, { force: true });
  }
  #kept(c) { return path.join(made, `${digest(this.#common, c)}.o`); }
  take(c, to) { const kept = this.#kept(c), now = new Date(); try { fs.copyFileSync(kept, to); fs.utimesSync(kept, now, now); return true; } catch { return false; } }
  keep(c, from) { const kept = this.#kept(c), half = `${kept}.${process.pid}`; fs.copyFileSync(from, half); fs.renameSync(half, kept); }
}

const runtimeParts = ['Igata.Basic', 'Igata.Traits', 'Igata.Crowd', 'Igata.Trail', 'Igata.Grid', 'Igata.Emits', 'Igata.Color', 'Igata.Camera', 'Igata.Draw', 'Igata.Spray', 'Igata.Spot', 'Igata.TileMap', 'Igata.Ui', 'Igata.Sound', 'Igata.Save', 'Igata.Chart', 'Igata.Test', 'Igata.Knob', 'Igata.Music', 'Igata'];
const engineParts = ['Igata.Basic', 'Igata.Trait', 'Igata.Traits', 'Igata.Crowd', 'Igata.Trail', 'Igata.Grid', 'Igata.Emits', 'Igata.Color', 'Igata.Camera', 'Igata.Draw', 'Igata.Spray', 'Igata.Spot', 'Igata.TileMap', 'Igata.Ui', 'Igata.Sound', 'Igata.Save', 'Igata.Chart', 'Igata.Readable', 'Igata.Test', 'Igata.Model', 'Igata.Stage', 'Igata.Palette', 'Igata.Pictures', 'Igata.Knob', 'Igata.Tuning', 'Igata.Actions', 'Igata.Saves', 'Igata.Music', 'Igata.Plays', 'Igata'];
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
  let dirty = !fresh, newest = 0;
  for (const m of engineParts) {
    const src = at(file(m) + '.lean'), olean = path.join(lib, file(m) + '.olean');
    if (dirty || Math.max(newest, mtime(src)) > mtime(olean)) {
      dirty = true; log(`エンジンを準備しています: ${m}`);
      const t = await run(tool('lean'), ['-o', olean, '-i', path.join(lib, file(m) + '.ilean'), '-c', path.join(gen, m + '.c'), src], { env: leanEnv });
      if (t.trim()) log(t.trim());
      const c = path.join(gen, m + '.c'); fs.writeFileSync(c, precomputeFloatLiterals(fs.readFileSync(c, 'utf8')));
    }
    newest = Math.max(newest, mtime(olean));
  }
  for (const m of ['Inside', 'Gives', 'Serve']) {
    const src = at('tools', `${m}.lean`), olean = path.join(lib, `${m}.olean`);
    if (!fresh || Math.max(newest, mtime(src)) > mtime(olean)) await run(tool('lean'), ['-o', olean, src], { env: leanEnv });
    newest = mtime(olean);
  }
  const stale = runtimeParts.filter(m => dirty || mtime(path.join(gen, m + '.c')) > mtime(path.join(objects('good'), m + '.o')));
  await Promise.all(stale.map(m => compile(m, 'good')));
  if (dirty || mtime(at('runtime/glue.c')) > mtime(path.join(objects('good'), 'glue.o'))) await compile('glue', 'good', { c: at('runtime/glue.c') });
  fs.writeFileSync(stampFile, stamp);
}

export class Compiler {
  constructor(game, { extra = [], settlesLater = false } = {}) { this.game = game; this.extra = extra; this.usual = settlesLater ? 'draft' : 'build'; }
  #mine = path.join(ours, String(++compilers)); #running = new Set();
  #track(job) { const done = () => this.#running.delete(job); this.#running.add(job); job.then(done, done); return job; }
  #compile(name, level, signal) { return this.#track(compile(name, level, { dir: this.#mine, c: path.join(this.#mine, name + '.c'), signal })); }
  #madeBefore = new MadeBefore();
  async #compileLasting(name, signal) {
    const c = fs.readFileSync(path.join(this.#mine, `${name}.c`)), o = path.join(this.#mine, 'good', `${name}.o`);
    if (!this.#madeBefore.take(c, o)) { await this.#compile(name, 'good', signal); this.#madeBefore.keep(c, o); }
  }
  #lean; #replies = []; #dead = null; #program = new Program(); #stale = new Set(); #delivered = null; #owed = true;
  #layout = { names: [], object: null }; #layouts = 0; #names = []; #serial = 0; #builds = 0; #building = false; #refining = Promise.resolve(); #stop = null;
  async start() {
    for (const l of Object.keys(levels)) fs.mkdirSync(path.join(this.#mine, l), { recursive: true });
    for (const d of fs.readdirSync(runs)) if (!alive(+d)) fs.rmSync(path.join(runs, d), { recursive: true, force: true });
    process.on('exit', () => { try { fs.rmSync(ours, { recursive: true, force: true }); } catch { } });
    this.#lean = spawn(tool('lean'), ['--run', at('tools/Main.lean'), ...this.extra], { cwd: this.game, env: leanEnv, stdio: ['pipe', 'pipe', 'pipe'] });
    let err = ''; this.#lean.stderr.on('data', d => { err = (err + d).slice(-4000); process.stderr.write(d); });
    readline.createInterface({ input: this.#lean.stdout }).on('line', l => this.#replies.shift()?.ok(l));
    this.#lean.on('exit', c => { this.#dead = new Error(`Leanが終了しました(${c})\n${err}`); for (const f of this.#replies.splice(0)) f.no(this.#dead); });
    await new Promise((ok, no) => this.#replies.push({ ok, no }));
  }
  #ask(line) {
    if (this.#dead) return Promise.reject(this.#dead);
    return new Promise((ok, no) => { this.#replies.push({ ok, no }); this.#lean.stdin.write(line + '\n'); });
  }
  stop() { const lean = this.#lean; return new Promise(ok => { if (!lean) return ok(); afterExit(lean, ok); lean.kill(); }); }

  async #check(how) {
    const r = JSON.parse(await this.#ask(`${how} ${path.relative(this.game, this.#mine).replaceAll('\\', '/')}`));
    for (const n of r.notes ?? []) if (n.file) n.file = path.relative(root, path.join(this.game, n.file)).replaceAll('\\', '/');
    for (const m of r.changed ?? []) { const c = path.join(this.#mine, m + '.c'); fs.writeFileSync(c, this.#program.write(m, fs.readFileSync(c, 'utf8'))); this.#stale.add(m); }
    return r;
  }

  check() { return this.#check(this.usual); }
  settled() { return this.#check('settle'); }
  afresh() { return this.#check('afresh'); }

  async build(first = 'quick') { this.#building = true; try { return await this.#rebuild(first); } finally { this.#building = false; } }
  async #rebuild(first) {
    this.#stop?.abort(); this.#builds++;
    const t0 = performance.now(); await Promise.allSettled(this.#running);
    const r = await this.check();
    const t1 = performance.now();
    if (!r.ok) return { ...r, times: { check: t1 - t0 } };
    this.#names = r.order; const made = this.#delivered ? await this.#patch(r.order) : await this.#whole(r.order, first);
    return { ...r, ...made, times: { check: t1 - t0, ...made.times } };
  }

  async #patch(names) {
    const t0 = performance.now(), parts = this.#program.since(this.#delivered, names), now = this.#program.inOrder(names);
    if (!parts.length) { this.#delivered = now; return { patch: null, times: {} }; }
    const sources = patchSources(parts).map((c, i) => { const name = `patch${i}`; fs.writeFileSync(path.join(this.#mine, `${name}.c`), c); return name; });
    this.#owed = true; await Promise.all(sources.map(m => this.#compile(m, 'quick')));
    const t1 = performance.now(), patch = await this.#link(sources.map(m => path.join(this.#mine, 'quick', m + '.o'))), t2 = performance.now();
    this.#delivered = now; return { patch, swapped: parts.length, times: { clang: t1 - t0, link: t2 - t1 } };
  }

  async #whole(names, level, signal) {
    const t0 = performance.now(), todo = names.filter(m => level === 'quick' || this.#stale.has(m)), now = this.#program.inOrder(names);
    const [layout, ...done] = await Promise.allSettled([this.#arrange(names), ...todo.map(m => level === 'good' ? this.#compileLasting(m, signal) : this.#compile(m, level, signal))]);
    if (signal?.aborted) return null;
    const bad = [layout, ...done].find(d => d.status === 'rejected'); if (bad) throw bad.reason;
    if (level === 'good') for (const m of todo) this.#stale.delete(m);
    this.#layout = layout.value;
    const t1 = performance.now(), wasm = await this.#link([...['glue', ...runtimeParts].map(m => path.join(objects('good'), m + '.o')), path.join(this.#mine, 'good', this.#layout.object + '.o'), ...names.map(m => path.join(this.#mine, level, m + '.o'))]), t2 = performance.now();
    if (signal?.aborted) return null;
    this.#delivered = now; this.#owed = level === 'quick'; return { wasm, times: { clang: t1 - t0, link: t2 - t1 } };
  }

  #sameLayout(names) { return names.join(' ') === this.#layout.names.join(' '); }
  async #arrange(names) {
    if (this.#sameLayout(names)) return this.#layout;
    const inits = ['Igata', ...names].map(m => 'initialize_' + m.replaceAll('_', '__').replaceAll('.', '_')), object = `modules${++this.#layouts}`;
    fs.writeFileSync(path.join(this.#mine, `${object}.c`), inits.map(f => `extern lean_object *${f}(uint8_t);`).join('\n')
      + `\nvoid game_modules(void) {\n${inits.map(f => `  lean_dec(${f}(1));`).join('\n')}\n}\n`);
    await this.#compile(object, 'good');
    return { names, object };
  }

  async settle() {
    if (this.#building) return null;
    const at = this.#builds, r = await this.#check('settle');
    if (r.stopped || at !== this.#builds || !r.ok) return r.ok === false && at === this.#builds ? r : null;
    if (!this.#owed && !r.order.some(m => this.#stale.has(m)) && this.#sameLayout(r.order)) return r;
    this.#stop?.abort(); const { signal } = this.#stop = new AbortController(), made = await this.#whole(r.order, 'good', signal);
    return made && { ...r, wasm: made.wasm };
  }

  refine() {
    this.#stop?.abort(); const { signal } = this.#stop = new AbortController();
    return this.#refining = this.#refining.catch(() => { }).then(() => this.#owed && !signal.aborted ? this.#whole(this.#names, 'good', signal) : null);
  }

  async #link(objects) {
    const out = path.join(this.#mine, `game${this.#serial++}.wasm`);
    await this.#track(run(tool('ld.lld'), ['-flavor', 'wasm', '-shared', '--experimental-pic', '--unresolved-symbols=import-dynamic', '--no-entry', '--export-dynamic', '--strip-debug', '-o', out, ...objects]));
    const bytes = fs.readFileSync(out); fs.rmSync(out); return bytes;
  }
}
