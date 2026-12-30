const text = new TextDecoder(), utf8 = new TextEncoder();

function needs(module) {
  const [section] = WebAssembly.Module.customSections(module, 'dylink.0');
  const b = new Uint8Array(section); let p = 0;
  const uint = () => { let r = 0, s = 0, c; do { c = b[p++]; r |= (c & 127) << s; s += 7; } while (c & 128); return r; };
  while (p < b.length) { const kind = b[p++], end = uint() + p; if (kind === 1) return { memory: uint(), align: uint(), table: uint() }; p = end; }
  return { memory: 0, align: 0, table: 0 };
}

export class Runtime {
  static async load(bytes, print = console.error) {
    const rt = new Runtime(), module = await WebAssembly.compile(bytes), imports = {};
    for (const i of WebAssembly.Module.imports(module)) (imports[i.module] ??= {})[i.name] = () => 0;
    let line = '';
    imports.wasi_snapshot_preview1.fd_write = (fd, iov, n, out) => {
      const v = new DataView(rt.x.memory.buffer); let total = 0;
      for (let i = 0; i < n; i++) {
        const at = v.getUint32(iov + i * 8, true), len = v.getUint32(iov + i * 8 + 4, true);
        line += text.decode(new Uint8Array(rt.x.memory.buffer, at, len)); total += len;
      }
      const parts = line.split('\n'); line = parts.pop(); for (const p of parts) print(p);
      v.setUint32(out, total, true); return 0;
    };
    imports.wasi_snapshot_preview1.proc_exit = c => { throw new Error(`ゲームが止まりました(${c})`); };
    rt.x = (await WebAssembly.instantiate(module, imports)).exports;
    rt.x._initialize?.(); rt.stack = rt.x.__stack_pointer.value; return rt;
  }

  async link(bytes, older = []) {
    const { x } = this, module = await WebAssembly.compile(bytes), need = needs(module), table = x.__indirect_function_table;
    const base = (x.malloc(need.memory + 64) + 15) & ~15; new Uint8Array(x.memory.buffer, base, need.memory).fill(0);
    const slots = table.grow(need.table || 1);
    const box = v => new WebAssembly.Global({ value: 'i32', mutable: true }, v);
    const env = { memory: x.memory, __indirect_function_table: table, __memory_base: base, __table_base: slots, __stack_pointer: x.__stack_pointer };
    const mem = {}, fn = {}, later = []; let own;
    const missing = n => { throw new Error(`ゲームが使う「${n}」が見つかりません`); };
    const before = n => older.findLast(o => n in o.own);
    for (const i of WebAssembly.Module.imports(module)) {
      if (i.module === 'env') {
        if (i.name in env) continue;
        env[i.name] = i.name === 'lean_initialize_runtime_module' && this.ready ? () => 0 : x[i.name] ?? before(i.name)?.own[i.name] ?? ((...a) => (own[i.name] ?? missing(i.name))(...a));
      } else if (i.module === 'GOT.mem') {
        mem[i.name] = box(x[i.name]?.value ?? 0);
        if (!x[i.name]) later.push(() => { mem[i.name].value = i.name in own ? own[i.name].value + base : (before(i.name) ?? missing(i.name)).address(i.name); });
      } else {
        fn[i.name] = box(0);
        later.push(() => { const k = table.grow(1); table.set(k, own[i.name] ?? x[i.name] ?? before(i.name)?.own[i.name] ?? missing(i.name)); fn[i.name].value = k; });
      }
    }
    own = (await WebAssembly.instantiate(module, { env, 'GOT.mem': mem, 'GOT.func': fn })).exports;
    for (const f of later) f();
    own.__wasm_apply_data_relocs?.(); own.__wasm_call_ctors?.();
    return { own, mem, address: n => own[n].value + base };
  }

  boot({ own }) { own.boot(); this.ready = true; }

  takeOver(older, { own, address }) {
    const { __indirect_function_table: table, memory } = this.x, undo = [];
    for (const [name, value] of Object.entries(own)) {
      if (typeof value === 'function') continue;
      const [, running] = name.match(/^newer_[a-z]+?_(\w+)$/) ?? [];
      if (!running) { for (const { mem } of older) if (mem[name]) { const was = mem[name].value; mem[name].value = address(name); undo.push(() => { mem[name].value = was; }); } continue; }
      let slot; for (const o of older) if (name in o.own) {
        if (slot === undefined) { slot = table.grow(1); table.set(slot, own[running]); }
        const at = o.address(name), was = new DataView(memory.buffer).getUint32(at, true); new DataView(memory.buffer).setUint32(at, slot, true);
        undo.push(() => new DataView(memory.buffer).setUint32(at, was, true));
      }
    }
    return () => undo.reverse().forEach(f => f());
  }
  floats(ptr, n) { return new Float64Array(this.x.memory.buffer, ptr, n); }
  withText(words, use) { const b = utf8.encode(words + '\0'), at = this.x.malloc(b.length); new Uint8Array(this.x.memory.buffer).set(b, at); try { return use(at); } finally { this.x.free(at); } }
  string(ptr) { const b = new Uint8Array(this.x.memory.buffer); let e = ptr; while (b[e]) e++; return text.decode(b.subarray(ptr, e)); }
}

const TICKS_PER_MARK = 60;
const TOUCH = 1;
const readActions = text => text.split('\n').filter(Boolean).map((line, i) => { const [name, label, sources, signals, kind] = line.split('\t'); return { name, label, sources: sources.split(' '), signals: signals.split(' '), kind, bit: 2 << i }; });

export const held = (actions, signals) => actions.reduce((h, c) => c.signals.some(s => signals.has(s)) ? h | c.bit : h, signals.has('Pointer') ? TOUCH : 0) >>> 0;
const translator = (from, actions) => {
  const pairs = from.map((name, i) => [2 << i, actions.find(c => c.name === name)?.bit ?? 0]);
  return ([held, ...rest]) => [pairs.reduce((h, [was, now]) => held & was ? h | now : h, held & TOUCH) >>> 0, ...rest];
};

export class Session {
  constructor(runtime, seed = 1, saved = null) { this.rt = runtime; this.seed = seed >>> 0; this.saved = saved; this.log = []; this.marks = []; this.tick = 0; this.state = 0; this.values = null; this.fingerprint = null; this.code = null; this.modules = []; this.actions = []; }

  get live() { return this.tick >= this.log.length; }
  get saves() { return 'game_saved' in this.game; }

  tune(values) {
    for (const v of values) this.game.push(v);
    const ok = !!this.game.tune(); if (ok) this.values = [...values]; return ok;
  }

  mustTune(values) { if (!this.tune(values)) throw new Error('調整値が範囲の外にあります'); }

  async load(code, read, fingerprint, values) {
    const { rt } = this, had = this.values, grown = this.code?.whole === code.whole && this.code.patches.every((p, i) => p === code.patches[i]);
    const running = grown ? this.modules : [], next = [...running];
    for (const url of grown ? code.patches.slice(this.code.patches.length) : [code.whole, ...code.patches]) next.push(await rt.link(await read(url), next));
    const old = this.game, undo = []; let actions;
    try {
      for (let i = running.length; i < next.length; i++) { if (i) undo.push(rt.takeOver(next.slice(0, i), next[i])); rt.boot(next[i]); }
      this.game = next[0].own; if (!this.tune(values ?? had)) throw new Error('調整値が範囲の外にあります'); actions = readActions(rt.string(this.game.actions()));
    } catch (e) { rt.x.__stack_pointer.value = rt.stack; this.game = old; undo.reverse().forEach(f => f()); throw e; }
    this.adopt(actions); this.game.forgetCues(); this.code = code; this.modules = next;
    const same = !!this.state && fingerprint !== null && fingerprint === this.fingerprint;
    this.fingerprint = fingerprint;
    if (!same) this.restart();
    return same;
  }

  adopt(actions) {
    const was = this.actions.map(c => c.name); this.actions = actions;
    if (was.join() !== this.actions.map(c => c.name).join()) this.log = this.log.map(translator(was, this.actions));
  }

  begun(saved) { const state = this.game.init(this.seed) >>> 0; return this.saves && saved !== null ? this.rt.withText(saved, at => this.game.restore(state, at)) >>> 0 : state; }
  reads(saved) { if (saved === null) return true; const state = this.begun(saved), same = this.toSave(state) === saved; this.game.release(state); return same; }
  restart() {
    this.dropMarks(-1); if (this.state) this.game.release(this.state);
    this.state = this.begun(this.saved); this.tick = 0; this.mark();
  }
  fresh(seed, saved = null) { this.seed = seed >>> 0; this.saved = saved; this.log = []; this.restart(); }

  dropMarks(after) { while (this.marks.length && this.marks.at(-1).tick > after) this.game.release(this.marks.pop().state); }
  mark() {
    if (this.marks.length && this.marks.at(-1).tick >= this.tick) return;
    this.game.retain(this.state); this.marks.push({ tick: this.tick, state: this.state });
    const i = this.marks.findIndex(m => m.tick < this.tick - 60 * TICKS_PER_MARK && m.tick % (10 * TICKS_PER_MARK) !== 0);
    if (i > 0) this.game.release(this.marks.splice(i, 1)[0].state);
  }

  after(state, log, tick) { const [held, x, y] = log[tick], before = tick ? log[tick - 1][0] : 0; return this.game.step(state, held, held & ~before, x, y) >>> 0; }
  step(input) {
    if (this.live) this.log.push([input.held >>> 0, Math.round(input.x), Math.round(input.y)]);
    this.state = this.after(this.state, this.log, this.tick);
    this.tick++; if (this.tick % TICKS_PER_MARK === 0) this.mark();
  }

  seek(tick, budget = Infinity) {
    tick = Math.max(0, Math.min(tick, this.log.length));
    if (this.goal !== tick) {
      this.goal = tick; this.dropMarks(tick);
      const m = this.marks.at(-1);
      if (tick < this.tick || m.tick > this.tick) this.back(m);
    }
    const end = performance.now() + budget;
    while (this.tick < tick) { this.step(); if ((this.tick & 7) === 0 && performance.now() > end) return false; }
    this.goal = undefined; return true;
  }
  back(m) { this.game.retain(m.state); const s = this.state; this.state = m.state; this.tick = m.tick; if (s) this.game.release(s); }
  leakBrokenState() { this.state = 0; }
  resetStack() { this.rt.x.__stack_pointer.value = this.rt.stack; }
  recover() { this.resetStack(); this.leakBrokenState(); this.goal = undefined; this.back(this.marks.at(-1)); }
  cut() { this.log.length = this.tick; this.dropMarks(this.tick); }

  draw(state = this.state) { const p = this.game.draw(state); return this.rt.floats(p, this.game.count()); }
  sounds() { const p = this.game.hear(); return this.rt.floats(p, this.game.count()); }
  music(state = this.state) { if (!('game_music' in this.game)) return new Float64Array(); const p = this.game.music(state); return this.rt.floats(p, this.game.count()); }
  pictures() { if (!('game_pictures' in this.game)) return new Float64Array(); const p = this.game.pictures(); return this.rt.floats(p, this.game.count()).slice(); }
  toSave(state = this.state) { return this.saves ? this.rt.string(this.game.saved(state)) : null; }
  dump() { return this.rt.string(this.game.dump(this.state)); }
  hash() { let h = 0xcbf29ce484222325n; for (const c of utf8.encode(this.dump())) h = ((h ^ BigInt(c)) * 0x100000001b3n) & 0xffffffffffffffffn; return h.toString(16).padStart(16, '0'); }

  save() {
    const runs = [];
    for (const e of this.log) { const l = runs.at(-1); if (l && l[1] === e[0] && l[2] === e[1] && l[3] === e[2]) l[0]++; else runs.push([1, ...e]); }
    return { seed: this.seed, saved: this.reads(this.saved) ? this.saved : null, ticks: this.log.length, tuning: this.values, actions: this.actions.map(c => c.name), runs };
  }
  open(data) {
    if (!data.actions) throw new Error('操作の名前が無い、古い記録です');
    if (!this.reads(data.saved ?? null)) throw new Error('記録を始めた時に残っていた物を、いまのゲームでは読めません');
    const log = data.runs.flatMap(([n, ...e]) => Array.from({ length: n }, () => e));
    if (data.tuning) { if (data.tuning.length !== this.values.length) throw new Error('記録の調整値の数が、現在のゲームと違います'); this.mustTune(data.tuning); }
    this.seed = data.seed >>> 0; this.saved = data.saved ?? null; this.log = log.map(translator(data.actions, this.actions)); this.restart();
  }
}

export class Encore {
  #session; #log; #marks; #state; #values;
  constructor(session, from, to) {
    this.#session = session; this.#log = session.log.slice(0, to); this.#values = session.values.join();
    const past = session.marks.filter(m => m.tick <= to); this.#marks = past.slice(past.findLastIndex(m => m.tick <= from)); for (const m of this.#marks) session.game.retain(m.state);
    const first = this.#marks.shift(); this.#state = first.state; this.tick = first.tick;
  }
  step() {
    const s = this.#session; if (s.values.join() !== this.#values) throw new Error('途中で、調整値が変わりました');
    const given = this.#state; this.#leakBrokenState();
    this.#state = this.#ask(() => s.after(given, this.#log, this.tick++));
    if (this.#marks[0]?.tick === this.tick) { s.game.release(this.#state); this.#state = this.#marks.shift().state; }
  }
  #leakBrokenState() { this.#state = 0; }
  #ask(f) { try { return f(); } catch (e) { this.#session.resetStack(); throw e; } }
  draw() { return this.#ask(() => this.#session.draw(this.#state)); }
  sounds() { return this.#ask(() => this.#session.game.cueCount() ? this.#session.sounds() : null); }
  music() { return this.#ask(() => this.#session.music(this.#state)); }
  close() { for (const { state } of [{ state: this.#state }, ...this.#marks]) if (state) this.#session.game.release(state); this.#marks = []; }
}

export const withinRange = ({ lo, hi }, v) => typeof v === 'number' && lo <= v && v <= hi;
export const tuningValues = (knobs, changed = {}) => knobs.map(k => changed[k.name] ?? k.default);
