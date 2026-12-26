// ゲームの読み込み、記録、巻き戻し。画面には触らないので、ブラウザでもNode.jsでも同じ物が動く。

const text = new TextDecoder();

/** dylink.0 から、必要なメモリと関数表の大きさを読む。 */
function needs(module) {
  const [section] = WebAssembly.Module.customSections(module, 'dylink.0');
  const b = new Uint8Array(section); let p = 0;
  const uint = () => { let r = 0, s = 0, c; do { c = b[p++]; r |= (c & 127) << s; s += 7; } while (c & 128); return r; };
  while (p < b.length) { const kind = b[p++], end = uint() + p; if (kind === 1) return { memory: uint(), align: uint(), table: uint() }; p = end; }
  return { memory: 0, align: 0, table: 0 };
}

/** Leanの標準ライブラリ。最初に一度だけ読み、ゲームのコードは後から同じメモリへ足す。 */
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

  /** ゲームのコードを足す。古いコードも残るので、古い状態が持つ番地は有効なまま。 */
  async add(bytes) {
    const { x } = this, module = await WebAssembly.compile(bytes), need = needs(module), table = x.__indirect_function_table;
    const base = (x.malloc(need.memory + 64) + 15) & ~15; new Uint8Array(x.memory.buffer, base, need.memory).fill(0);
    const slots = table.grow(need.table || 1);
    const box = v => new WebAssembly.Global({ value: 'i32', mutable: true }, v);
    const env = { memory: x.memory, __indirect_function_table: table, __memory_base: base, __table_base: slots, __stack_pointer: x.__stack_pointer };
    const mem = {}, fn = {}, later = []; let game;
    const missing = n => { throw new Error(`ゲームが使う「${n}」が見つかりません`); };
    for (const i of WebAssembly.Module.imports(module)) {
      if (i.module === 'env') {
        if (i.name in env) continue;
        // 標準ライブラリの初期化は一度だけでよい
        env[i.name] = i.name === 'lean_initialize_runtime_module' && this.ready ? () => 0 : x[i.name] ?? ((...a) => (game[i.name] ?? missing(i.name))(...a));
      } else if (i.module === 'GOT.mem') {
        mem[i.name] = box(x[i.name]?.value ?? 0);
        if (!x[i.name]) later.push(() => { mem[i.name].value = (game[i.name] ?? missing(i.name)).value + base; });
      } else {
        fn[i.name] = box(0);
        later.push(() => { const k = table.grow(1); table.set(k, game[i.name] ?? x[i.name] ?? missing(i.name)); fn[i.name].value = k; });
      }
    }
    game = (await WebAssembly.instantiate(module, { env, 'GOT.mem': mem, 'GOT.func': fn })).exports;
    for (const f of later) f();
    game.__wasm_apply_data_relocs?.(); game.__wasm_call_ctors?.(); game.boot(); this.ready = true;
    return game;
  }
  floats(ptr, n) { return new Float64Array(this.x.memory.buffer, ptr, n); }
  string(ptr) { const b = new Uint8Array(this.x.memory.buffer); let e = ptr; while (b[e]) e++; return text.decode(b.subarray(ptr, e)); }
}

const EVERY = 60; // 1秒ごとに状態を控える

/** 1回のプレイ。入力の記録、状態の控え、コードの差し替えを受け持つ。 */
export class Session {
  constructor(runtime, seed = 1) { this.rt = runtime; this.seed = seed >>> 0; this.log = []; this.marks = []; this.tick = 0; this.state = 0; this.values = null; this.fingerprint = null; }

  get live() { return this.tick >= this.log.length; }

  /** 調整値を入れる。範囲外なら何も変えずに false を返す。 */
  tune(values) {
    for (const v of values) this.game.push(v);
    const ok = !!this.game.tune(); if (ok) this.values = [...values]; return ok;
  }

  /** 新しいコードに差し替える。状態の型が同じなら今の状態を保つ。違うなら最初からの再生が要る。 */
  async load(bytes, fingerprint, values) {
    const old = this.game, had = this.values; this.game = await this.rt.add(bytes);
    if (!this.tune(values ?? had)) { this.game = old; throw new Error('調整値が範囲の外にあります'); }
    const same = !!this.state && fingerprint !== null && fingerprint === this.fingerprint;
    this.fingerprint = fingerprint;
    if (!same) this.restart();
    return same;
  }

  /** 記録は残したまま、最初の状態に戻す。 */
  restart() {
    this.dropMarks(-1); if (this.state) this.game.release(this.state);
    this.state = this.game.init(this.seed) >>> 0; this.tick = 0; this.mark();
  }
  /** 記録も捨てて、新しく始める。 */
  fresh(seed) { this.seed = seed >>> 0; this.log = []; this.restart(); }

  dropMarks(after) { while (this.marks.length && this.marks.at(-1).tick > after) this.game.release(this.marks.pop().state); }
  mark() {
    if (this.marks.length && this.marks.at(-1).tick >= this.tick) return;
    this.game.retain(this.state); this.marks.push({ tick: this.tick, state: this.state });
    // 古い控えは10秒おきに間引く
    const i = this.marks.findIndex(m => m.tick < this.tick - 60 * EVERY && m.tick % (10 * EVERY) !== 0);
    if (i > 0) this.game.release(this.marks.splice(i, 1)[0].state);
  }

  /** 1ステップ進める。記録が残っていればそれを使い、無ければ渡された入力を記録する。 */
  step(input) {
    if (this.live) this.log.push([input.held >>> 0, Math.round(input.x), Math.round(input.y)]);
    const [held, x, y] = this.log[this.tick], before = this.tick ? this.log[this.tick - 1][0] : 0;
    // 途中で止まっても戻れるように、直近の控えは必ず残っている
    this.state = this.game.step(this.state, held, held & ~before, x, y) >>> 0;
    this.tick++; if (this.tick % EVERY === 0) this.mark();
  }

  /** `tick` の時点へ移る。いちばん近い控えから、いまのコードで計算し直す。`budget` ミリ秒で打ち切り、着いたかを返す。 */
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
  /** 計算が途中で壊れた時に、最後の控えへ戻る。壊れた状態には触らない。 */
  recover() { this.rt.x.__stack_pointer.value = this.rt.stack; this.state = 0; this.goal = undefined; this.back(this.marks.at(-1)); }
  /** いまより先の記録を捨てて、ここから操作し直す。 */
  cut() { this.log.length = this.tick; this.dropMarks(this.tick); }

  draw() { const p = this.game.draw(this.state); return this.rt.floats(p, this.game.count()); }
  sounds() { const p = this.game.hear(); return this.rt.floats(p, this.game.count()); }
  dump() { return this.rt.string(this.game.dump(this.state)); }
  /** 状態の指紋。2つの再生が同じ結果になったかを比べる。 */
  hash() { let h = 0xcbf29ce484222325n; for (const c of new TextEncoder().encode(this.dump())) h = ((h ^ BigInt(c)) * 0x100000001b3n) & 0xffffffffffffffffn; return h.toString(16).padStart(16, '0'); }

  /** 記録をJSONにする。同じ入力が続く所はまとめる。 */
  save() {
    const runs = [];
    for (const e of this.log) { const l = runs.at(-1); if (l && l[1] === e[0] && l[2] === e[1] && l[3] === e[2]) l[0]++; else runs.push([1, ...e]); }
    return { seed: this.seed, ticks: this.log.length, tuning: this.values, runs };
  }
  open(data) { this.seed = data.seed >>> 0; this.log = data.runs.flatMap(([n, ...e]) => Array.from({ length: n }, () => e)); this.restart(); }
}

/** 調整値の宣言と、書き換えた値から、渡す数の列を作る。 */
export const tuningValues = (knobs, changed = {}) => knobs.map(k => changed[k.name] ?? k.default);
