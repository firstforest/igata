import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { root, buildEngine, Compiler } from './build.mjs';
import { inGame, inRoot, thumbnailOf } from './games.mjs';
import { modelMarkdown } from './model.mjs';
import { forkPoint, modelAt, nameOfCommit } from './before.mjs';
import { addTheme, recolor } from './palette.mjs';
import { homeOfPictures, matchPictures, picturesOnDisk, removePicture, replacePicture } from './pictures.mjs';
import { withinRange } from '../host/core.js';

const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.wasm': 'application/wasm' };
const code = game => inGame(game, 'Game'), tuningFile = game => inGame(game, 'Game/tuning.json');
const isRecord = v => typeof v === 'object' && v !== null && !Array.isArray(v);
function readTuning(game) {
  const file = tuningFile(game); if (!fs.existsSync(file)) return { tuning: {} };
  try { const tuning = JSON.parse(fs.readFileSync(file, 'utf8')); if (!isRecord(tuning)) throw new Error('「名前: 値」の組で書きます'); return { tuning }; }
  catch (e) { return { unreadable: `${inRoot(file)} を読めません。${e.message}` }; }
}

export class Project {
  state = { code: null, notes: [] }; serial = 0; #recent = []; #born = Date.now().toString(36); wasm = new Map(); tuning = {}; #unreadable; #onDisk = []; #replaced = [];
  constructor(game, { extra, settlesLater } = {}) { this.game = game; this.extra = extra; this.settlesLater = settlesLater; }
  async start(log, level) { this.adoptTuning(readTuning(this.game)); this.adoptPictures(picturesOnDisk(this.game)); await buildEngine(log); this.compiler = new Compiler(inGame(this.game), this); try { await this.compiler.start(); return await this.refresh(level); } catch (e) { this.compiler.stop(); throw e; } }
  adoptTuning({ tuning = this.tuning, unreadable }) { this.tuning = tuning; this.#unreadable = unreadable; Object.assign(this.state, this.#tuned()); }
  get tuningProblem() {
    const out = this.model?.knobs.filter(k => k.name in this.tuning && !withinRange(k, this.tuning[k.name])).map(k => `「${k.label}」は ${k.lo} から ${k.hi} まで`);
    return this.#unreadable ?? (out?.length ? `${inRoot(tuningFile(this.game))} の値が範囲の外です。${out.join('、')}` : undefined);
  }
  adoptPictures(onDisk) { this.#replaced = this.#onDisk; this.#onDisk = onDisk; Object.assign(this.state, this.#pictured()); }
  #pictured() { return this.model ? matchPictures(this.game, this.model.pictures, this.#onDisk) : { pictures: [], pictureProblem: undefined }; }
  get pictureProblem() { return this.#pictured().pictureProblem; }
  readPicture = url => [...this.#onDisk, ...this.#replaced].find(p => p.url === url)?.bytes;
  #tuned() { return { tuning: this.tuning, tuningProblem: this.tuningProblem }; }
  #publish(r, { sameCode, ...more }) {
    const id = `${this.#born}-${++this.serial}`, bytes = r.wasm ?? r.patch, url = `/game/${id}.wasm`, { code } = this.state; if (bytes) this.wasm.set(url, bytes);
    const now = r.wasm ? { whole: url, patches: [] } : bytes ? { ...code, patches: [...code.patches, url] } : code;
    this.#recent = [...this.#recent, now].slice(-4); const wanted = new Set(this.#recent.flatMap(c => [c.whole, ...c.patches])); for (const u of this.wasm.keys()) if (!wanted.has(u)) this.wasm.delete(u);
    return this.state = { kind: 'code', id, edition: sameCode ? this.state.edition : id, code: now, fingerprint: r.fingerprint, knobs: r.model.knobs, palette: r.model.palette, notes: [], ...this.#tuned(), ...this.#pictured(), ...more };
  }
  async refresh(level) {
    const r = level === 'none' ? await this.compiler.check() : await this.compiler.build(level);
    if (!r.ok) { this.state = { ...this.state, kind: 'errors', notes: r.notes.filter(n => n.severity === 'error') }; return r; }
    this.last = r; this.#show(r.model); if (level !== 'none') this.#publish(r, { sound: r.changed.length === 1 && r.changed[0] === r.hears });
    return r;
  }
  read = url => this.wasm.get(url);
  #show(model) {
    const md = modelMarkdown(model), file = inGame(this.game, 'model.md'), moved = JSON.stringify(model) !== JSON.stringify(this.model); this.model = model;
    if (!this.extra && (!fs.existsSync(file) || fs.readFileSync(file, 'utf8') !== md)) fs.writeFileSync(file, md);
    return moved;
  }
  async refine() { const r = await this.compiler.refine(); return r && this.#publish({ ...this.last, ...r }, { quiet: true, sameCode: true }); }
  async settle() {
    const r = await this.compiler.settle(); if (!r) return null;
    if (!r.ok) return this.state = { ...this.state, kind: 'errors', notes: r.notes.filter(n => n.severity === 'error') };
    const wasWrong = this.state.kind === 'errors', moved = this.#show(r.model); this.last = { ...this.last, ...r };
    return r.wasm || moved || wasWrong ? this.#publish({ ...this.last, wasm: r.wasm, patch: null }, { quiet: true, sameCode: !wasWrong, model: moved }) : null;
  }
}

const body = async q => { const parts = []; for await (const c of q) parts.push(c); return Buffer.concat(parts); };

export function serve(project, { port = 5180, onPainted, shot } = {}) {
  const pages = new Set(), waits = new Map();
  const send = m => { for (const p of pages) p.write(`data: ${JSON.stringify(m)}\n\n`); };
  const server = http.createServer(async (q, r) => {
    const { pathname: url, searchParams } = new URL(q.url, 'http://localhost');
    const reply = (data, type = 'application/json', status = 200) => { r.writeHead(status, { 'content-type': type, 'cache-control': 'no-store' }); r.end(typeof data === 'string' || Buffer.isBuffer(data) ? data : JSON.stringify(data)); };
    try {
      if (!/^(localhost|127\.0\.0\.1)(:\d+)?$/.test(q.headers.host ?? '')) { r.writeHead(403); return r.end(); }
      if (q.method === 'POST') {
        if (q.headers.origin && q.headers.origin !== `http://${q.headers.host}`) { r.writeHead(403); return r.end(); }
        const data = await body(q);
        if (url === '/shot') { reply({}); return shot?.done(data); }
        if (url === '/thumbnail') { if (searchParams.get('game') !== project.game) return reply('ほかのゲームの画面です。ページを開き直します。', 'text/plain; charset=utf-8', 409); const file = thumbnailOf(project.game); fs.writeFileSync(file, data); return reply({ file: inRoot(file) }); }
        if (url === '/picture' || url === '/no-picture') {
          if (searchParams.get('game') !== project.game) return reply({ error: 'ほかのゲームの画面です。ページを開き直します。' });
          const names = (project.model?.pictures ?? []).map(p => p.name), name = searchParams.get('name');
          try { if (url === '/picture') replacePicture(project.game, names, name, data); else removePicture(project.game, names, name); return reply({}); } catch (e) { return reply({ error: e.message }); }
        }
        const j = JSON.parse(data);
        if (url === '/shot-failed') { reply({}); return shot?.fail(new Error(j.text)); }
        if (url === '/tuning') { fs.writeFileSync(tuningFile(project.game), JSON.stringify(j, null, 2) + '\n'); return reply({}); }
        if (url === '/palette' || url === '/theme') { try { (url === '/theme' ? addTheme : recolor)(project.game, j); return reply({}); } catch (e) { return reply({ error: e.message }); } }
        if (url === '/replay') { const dir = inGame(project.game, 'replays'); fs.mkdirSync(dir, { recursive: true }); const file = path.join(dir, `${new Date().toISOString().slice(0, 19).replaceAll(':', '')}.json`); fs.writeFileSync(file, JSON.stringify(j)); return reply({ file: inRoot(file) }); }
        if (url === '/painted') { const w = waits.get(j.id); waits.delete(j.id); const total = w ? performance.now() - w.t0 : 0; reply({ total }); return w && onPainted?.({ ...w, ...j, total }); }
      }
      if (url === '/events') { r.writeHead(200, { 'content-type': 'text/event-stream', 'cache-control': 'no-store' }); r.write(`data: ${JSON.stringify({ ...project.state, kind: 'code', quiet: true, game: project.game })}\n\n`); pages.add(r); q.on('close', () => pages.delete(r)); return; }
      if (url === '/state') return reply({ ...project.state, kind: 'code', game: project.game });
      if (url === '/model.json') return reply(project.model ?? {});
      if (url === '/model-before.json') {
        try { const commit = forkPoint(searchParams.get('since') || 'main'); return reply({ commit: nameOfCommit(commit), model: await modelAt(project.game, commit) }); }
        catch (e) { return reply({ error: e.message }, types['.json'], 409); }
      }
      if (url === '/shot-input') return reply(shot?.input ?? {});
      if (url === '/runtime.wasm') return reply(fs.readFileSync(path.join(root, 'runtime/rt.wasm')), types['.wasm']);
      if (project.wasm.has(url)) return reply(project.wasm.get(url), types['.wasm']);
      const picture = project.readPicture(url); if (picture) return reply(picture, 'image/png');
      const file = path.join(root, 'host', path.normalize(url === '/' ? 'index.html' : url));
      if (file.startsWith(path.join(root, 'host') + path.sep) && fs.existsSync(file)) return reply(fs.readFileSync(file), types[path.extname(file)] ?? 'application/octet-stream');
      r.writeHead(404); r.end();
    } catch (e) { r.writeHead(500); r.end(String(e)); }
  });
  return new Promise((ok, no) => { server.on('error', no); server.listen(port, '127.0.0.1', () => ok({ server, send, waits, port: server.address().port, close() { for (const p of pages) p.end(); server.close(); server.closeAllConnections(); } })); });
}

const list = notes => notes.map(n => `  ${n.file ? `${n.file}:${n.line}:${n.column} ` : ''}${n.text}`).join('\n');

export async function dev({ game, port, log = console.log, onPainted } = {}) {
  const seen = new Map(); const snapshot = () => { let moved = false; for (const f of fs.readdirSync(code(game))) { if (!f.endsWith('.lean')) continue; const s = fs.readFileSync(path.join(code(game), f), 'utf8'); if (seen.get(f) !== s) { seen.set(f, s); moved = true; } } return moved; };
  snapshot(); const project = new Project(game, { settlesLater: true }); log('準備しています…'); const first = await project.start(log);
  if (!first.ok) log('型エラーがあります\n' + list(project.state.notes));
  const web = await serve(project, { port, onPainted: p => { log(`反映 ${(p.total / 1000).toFixed(2)}秒  ${p.what}${p.kept ? '' : '  (状態の型が変わったので、最初から再生)'}`); onPainted?.(p); } });
  let since = 0, busy = false, again = false;
  let told = JSON.stringify([project.tuning, project.tuningProblem]); for (const problem of [project.tuningProblem, project.pictureProblem]) if (problem) log(problem);
  const settle = () => project.settle().then(q => q && web.send(q)), report = e => log(String(e.message ?? e));
  const finish = r => { if (r.ok) project.refine().then(q => { if (q) web.send(q); return settle(); }).catch(report); else if (r.doubtful) settle().catch(report); };
  async function work() {
    if (busy) { again = true; return; } busy = true;
    try {
      do {
        again = false; const t0 = since; if (!snapshot()) break;
        const r = await project.refresh(), m = project.state;
        if (!r.ok) { log('型エラー(画面は直前のコードのまま動いています)\n' + list(m.notes)); web.send(m); finish(r); continue; }
        web.waits.set(m.id, { t0, what: r.changed.join(' '), times: r.times }); web.send(m);
        finish(r);
      } while (again);
    } catch (e) { log(String(e.stack ?? e)); web.send({ kind: 'errors', notes: [{ text: String(e.message ?? e) }] }); if (project.last) settle().catch(report); } finally { busy = false; }
  }
  function retune(read, t0) {
    project.adoptTuning(read); const { tuning, tuningProblem } = project, news = JSON.stringify([tuning, tuningProblem]); if (news === told) return; told = news;
    if (tuningProblem) log(tuningProblem);
    const id = `t${++project.serial}`; web.waits.set(id, { t0, what: '調整値', times: {} }); web.send({ kind: 'tuning', id, tuning, tuningProblem });
  }
  const shownPictures = () => JSON.stringify([project.state.pictures, project.state.pictureProblem]);
  function rehang(onDisk, t0) {
    const before = shownPictures(); project.adoptPictures(onDisk); if (shownPictures() === before) return; const { pictures, pictureProblem } = project.state;
    if (pictureProblem) log(pictureProblem);
    const id = `p${++project.serial}`; web.waits.set(id, { t0, what: '画像', times: {} }); web.send({ kind: 'pictures', id, pictures, pictureProblem });
  }
  let halfDrawn, drawnAt = null, inPictures;
  function lookAtPictures(patient) {
    try { const onDisk = picturesOnDisk(game); if (patient && onDisk.some(p => !p.whole)) return void (halfDrawn = setTimeout(lookAtPictures, 200, false)); rehang(onDisk, drawnAt); }
    catch (e) { if (patient) return void (halfDrawn = setTimeout(lookAtPictures, 200, false)); log(String(e.message ?? e)); }
    drawnAt = null;
  }
  const picturesMoved = () => { drawnAt ??= performance.now(); clearTimeout(halfDrawn); halfDrawn = setTimeout(lookAtPictures, 10, true); };
  function watchPictures() {
    inPictures?.close(); inPictures = null; picturesMoved(); if (!fs.existsSync(homeOfPictures(game))) return;
    try { inPictures = fs.watch(homeOfPictures(game), picturesMoved); } catch (e) { if (e.code === 'ENOENT') return; throw e; }
    inPictures.on('error', () => { inPictures?.close(); inPictures = null; });
  }
  fs.mkdirSync(homeOfPictures(game), { recursive: true }); watchPictures();
  const besideGame = fs.watch(inGame(game), (_, f) => { if (f === path.basename(homeOfPictures(game))) watchPictures(); });
  let timer, halfSaved;
  const watcher = fs.watch(code(game), (_, f) => {
    if (f === 'tuning.json') {
      clearTimeout(halfSaved); const t0 = performance.now(), read = readTuning(game);
      if (read.unreadable) halfSaved = setTimeout(() => retune(readTuning(game), t0), 100); else retune(read, t0);
      return;
    }
    if (f && !String(f).endsWith('.lean')) return; clearTimeout(timer); if (!since || !timer) since = performance.now(); timer = setTimeout(() => { timer = null; work(); }, 4);
  });
  retune(readTuning(game), performance.now()); finish(first); since = performance.now(); work();
  log(`\n  http://localhost:${web.port}\n\n${inRoot(code(game))}/ のファイルを保存すると、すぐ画面に反映されます。止めるには Ctrl+C。`);
  return { ...web, project, stop() { clearTimeout(halfSaved); clearTimeout(halfDrawn); watcher.close(); inPictures?.close(); besideGame.close(); web.close(); project.compiler.stop(); } };
}
