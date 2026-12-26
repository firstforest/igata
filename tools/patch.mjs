const letters = { 'lean_object*': 'o', double: 'd', uint8_t: 'b', uint16_t: 'h', uint32_t: 'i', uint64_t: 'l', size_t: 'z', float: 'f', 'lean_object**': 'p' };
const letter = type => { const t = type.replaceAll(' ', ''); if (!letters[t]) throw new Error(`Cの型「${type}」の渡し方が分かりません`); return letters[t]; };

export function precomputeFloatLiterals(src) {
  const known = new Map();
  for (const [, v, n, b] of src.matchAll(/^(v_\w+) = (?:lean_unsigned_to_nat\((\d+)u\)|([01]));$/gm)) known.set(v, known.has(v) && known.get(v) !== (n ?? b) ? null : n ?? b);
  return src.replace(/^(v_\w+ = )l_Float_ofScientific\((v_\w+), (v_\w+), (v_\w+)\);$/gm, (all, to, m, s, e) => {
    const [a, b, c] = [m, s, e].map(v => known.get(v)); return a == null || c == null ? all : `${to}${b === '1' ? `${a}e-${c}` : b === '0' ? `${a}e${c}` : `${s} ? ${a}e-${c} : ${a}e${c}`};`;
  });
}
const letPartsShareConstants = src => src.replace(/^(LEAN_EXPORT|extern) const /gm, '$1 ');
const letNewerVersionTakeOver = src => src.replace(/^LEAN_EXPORT ([\w ]+?\*?) ?(\w+)\((.*)\) ?\{$/gm, (all, type, name, params) => {
  if (name.startsWith('initialize_')) return all;
  const taken = params ? params.split(',').map(p => p.trim().match(/^(.*?) ?(\w+)$/)) : [];
  const newer = `newer_${letter(type)}${taken.map(([, t]) => letter(t)).join('')}_${name}`;
  return `${type} (*${newer})(${params || 'void'});\n${all}\nif (__builtin_expect(${newer} != 0, 0)) return ${newer}(${taken.map(([, , n]) => n).join(', ')});`;
});
export const readyForWasm = src => letNewerVersionTakeOver(letPartsShareConstants(precomputeFloatLiterals(src)));

const wordsIn = text => new Set(text.match(/\b(?!lean_|v_|(?:goto|return|if|else)\b)[A-Za-z_]\w*/g));

const definitions = raw => raw.split(/^(?=(?:LEAN_EXPORT|static) )/m).slice(1).map(text => {
  const [, how, name, next] = text.match(/^(LEAN_EXPORT|static) [^\n(;=[]*?(\w+)(\(|\[| ?=|;)/);
  return { name, seen: how === 'LEAN_EXPORT', isFunction: next === '(', keeps: name.startsWith('_init_'), words: wordsIn(text) };
});

class Part {
  constructor(raw) {
    this.raw = raw; this.c = readyForWasm(raw); this.start = raw.match(/\b(initialize_Part_n\d+)\(uint8_t builtin\) \{/)[1];
    this.definitions = definitions(raw).filter(d => d.name !== this.start && d.name !== '_G_initialized');
    this.exports = new Set(this.definitions.filter(d => d.seen).map(d => d.name));
    this.values = this.definitions.filter(d => d.seen && !d.isFunction).map(d => d.name);
    this.words = new Set(this.definitions.flatMap(d => [...d.words]));
  }
  spread(changed, isValue) {
    const reached = new Set(changed); let stale = false;
    for (let before = -1; before !== reached.size;) {
      before = reached.size;
      for (const d of this.definitions) for (const w of d.words) if (w !== d.name && reached.has(w)) { reached.add(d.name); stale ||= d.keeps || !d.isFunction && changed.has(w) && isValue(w); }
    }
    return { stale, reached };
  }
}

export class Program {
  #files = new Map(); #parts = new Map(); #users = new Map(); #values = new Map();
  write(file, code) {
    const at = code.lastIndexOf('\nLEAN_EXPORT lean_object *initialize_'), raws = code.slice(0, at).split(/(?=^#define _G_initialized )/m).filter(s => s.startsWith('#define'));
    const old = this.#files.get(file) ?? [], parts = raws.map(raw => this.#parts.get(raw) ?? new Part(raw)), kept = new Set(parts);
    for (const p of old) if (!kept.has(p)) this.#forget(p);
    for (const p of parts) if (!this.#parts.has(p.raw)) this.#learn(p);
    this.#files.set(file, parts); return parts.map(p => p.c).join('\n') + code.slice(at);
  }
  #learn(p) {
    this.#parts.set(p.raw, p);
    for (const w of p.words) this.#users.get(w)?.add(p) ?? this.#users.set(w, new Set([p]));
    for (const v of p.values) this.#values.set(v, p);
  }
  #forget(p) {
    this.#parts.delete(p.raw); for (const w of p.words) this.#users.get(w)?.delete(p);
    for (const v of p.values) if (this.#values.get(v) === p) this.#values.delete(v);
  }
  inOrder(files) { return files.flatMap(f => this.#files.get(f) ?? []); }

  since(delivered, files) {
    const all = this.inOrder(files), known = new Set(delivered), out = new Set(), reached = new Set(), todo = [];
    const reach = n => { if (!reached.has(n)) { reached.add(n); todo.push(n); } };
    const renew = p => { if (!out.has(p)) { out.add(p); p.exports.forEach(reach); } };
    for (const p of all) if (!known.has(p)) renew(p);
    while (todo.length) for (const p of this.#users.get(todo.pop()) ?? []) {
      if (out.has(p)) continue;
      const r = p.spread(reached, n => this.#values.has(n));
      if (r.stale) renew(p); else for (const n of p.exports) if (r.reached.has(n)) reach(n);
    }
    return all.filter(p => out.has(p));
  }
}

const BATCH = 60000;
export function patchSources(parts, most = 4) {
  const batches = []; let size = 0;
  for (const p of parts) { if (!batches.length || size > BATCH && batches.length < most) { batches.push([]); size = 0; } batches.at(-1).push(p.c); size += p.c.length; }
  const starts = parts.map(p => p.start);
  return [...batches.map(b => b.join('\n')), `${starts.map(s => `lean_object *${s}(uint8_t);`).join('\n')}\n__attribute__((export_name("boot"))) void boot(void) {\n${starts.map(s => `  lean_dec(${s}(1));`).join('\n')}\n}\n`];
}
