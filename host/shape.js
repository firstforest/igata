export const last = n => n.split('.').at(-1);
export const nameOf = x => x.label ?? last(x.name);
export const counts = { one: '1', maybe: '0..1', many: '*', crowd: '*', ref: '指す' };

export function ownership(model) {
  const types = new Map(model.types.map(t => [t.name, t])), edges = new Map(), crowds = new Set();
  const each = f => { for (const t of model.types) for (const v of t.variants) for (const x of v.fields) for (const [to, how] of x.holds) f(t, v, x, to, how); };
  each((t, v, f, to, how) => { if (how === 'crowd') crowds.add(to); });
  each((t, v, f, to, how) => {
    if (how === 'ref') { if (crowds.size !== 1) return; [to] = crowds; }
    if (!types.has(to) || f.proof) return;
    const label = f.label ?? (t.kind === 'choice' ? '' : f.name), key = `${t.name} ${to} ${how}`;
    if (!edges.has(key)) edges.set(key, { from: t.name, to, how, labels: [] });
    if (label) edges.get(key).labels.push(label);
  });
  return [...edges.values()];
}
export const variantName = (model, v) => v.label ?? (v.fields.length === 1 && v.fields[0].holds.length === 1 ? model.types.find(t => t.name === v.fields[0].holds[0][0])?.label : null) ?? v.name;
export const traitsOf = (model, t) => (t.traits ?? []).map(n => model.traits.find(x => x.name === n));
export const traitFields = (model, t) => new Set(traitsOf(model, t).flatMap(x => x.fields.map(f => f.name)));
export const holdersOf = (model, trait) => model.types.filter(t => t.traits?.includes(trait.name)).map(t => {
  const m = model.machines.find(m => m.states.some(s => s.name === t.name)); return m ? `${nameOf(m)}の${nameOf(t)}` : nameOf(t);
});

export function flowParts(model, flow) {
  const stages = new Map(model.stages.map(s => [s.name, s]));
  return { stages: flow.stages.map(s => stages.get(s)), links: flow.handovers.map(h => ({ from: h.from ?? 'start', to: h.to ?? 'end', text: h.type })) };
}

const spokenInputs = { arrows: '矢印', wasd: 'WASD', drag: '指でずらす', swipe: 'はらう', rightSide: '右側にふれる', pointer: '指すか触れる', leftButton: '左クリック', rightButton: '右ボタン', mouse: 'マウス', arrowLeft: '←', arrowRight: '→', arrowUp: '↑', arrowDown: '↓', escape: 'Esc' };
export const spokenInput = s => spokenInputs[s] ?? s.replace(/^(key|digit)/, '').replace(/^./, c => c.toUpperCase());

const withoutNote = label => label.replace(/\([^()]*\)$/, '');
const spokenPart = part => part === null ? '(読み取れない)' : part.map(c => withoutNote(nameOf(c)) + (c.value === null ? '' : ` ${c.value}`)).join('、') || 'なし';
export const giftText = g => (g.maker ? `${nameOf(g.maker)}: ` : '') + g.parts.map(spokenPart).join(' ← ');

const line = text => ({ text }), typed = (name, type) => ({ text: `${name}: ${type}`, name, type }), lines = texts => texts.map(t => typeof t === 'string' ? line(t) : t);
const rowsOf = (model, t) => t.kind === 'choice' ? t.variants.map(v => line('・' + variantName(model, v)))
  : [...traitsOf(model, t).map(x => ({ text: `◇ ${nameOf(x)}`, style: 'trait' })), ...t.variants[0].fields.filter(f => !traitFields(model, t).has(f.name)).map(f => f.proof ? { text: `条件: ${f.label ?? f.name}(${f.type})`, style: 'proof' } : line(`${f.label ?? f.name}: ${f.type}`))];

function joined(links) {
  const out = new Map();
  for (const { from, to, text } of links) { const k = `${from} ${to}`; if (out.has(k)) out.get(k).lines.push(line(text)); else out.set(k, { from, to, lines: [line(text)] }); }
  return [...out.values()];
}

export const movesOf = m => m.transitions.flatMap(t => t.to.map(to => ({ from: t.from, to: to.state, text: nameOf(to) })));
export const anyState = 'どの状態からでも', leavesAnyState = m => m.transitions.some(t => t.from === m.name);
function machineSheet(model, m) {
  const moves = movesOf(m), boxes = [], types = new Map(model.types.map(t => [t.name, t]));
  if (moves.some(x => !x.from)) boxes.push({ id: 'start', kind: 'start', rows: [] });
  for (const s of m.states) {
    const own = moves.filter(x => x.from === s.name && x.to === s.name).map(x => x.text), t = types.get(s.name);
    boxes.push({ id: s.name, title: nameOf(s), kind: 'state', rows: [...(t ? rowsOf(model, t) : []), ...own.map(n => ({ text: `↻ ${n}`, style: 'on', loop: n }))] });
  }
  if (leavesAnyState(m)) boxes.push({ id: m.name, title: anyState, kind: 'state', rows: [] });
  if (moves.some(x => !x.to)) boxes.push({ id: 'end', kind: 'end', rows: [] });
  return { id: m.name, title: nameOf(m), boxes, links: joined(moves.filter(x => x.from !== x.to).map(x => ({ from: x.from ?? 'start', to: x.to ?? 'end', text: x.text }))) };
}

function flowSheet(model, f) {
  const { stages, links } = flowParts(model, f), rows = s => s.systems.map(x => line(`・${nameOf(x)}`));
  return { id: f.name, title: nameOf(f), links: joined(links),
    boxes: [{ id: 'start', kind: 'start', rows: [] }, ...stages.map(s => ({ id: s.name, title: nameOf(s), rows: rows(s) })), { id: 'end', kind: 'end', rows: [] }] };
}

const table = (id, title, columns, things, cells) => ({ id, title, columns, rows: things.map(x => ({ id: x.name, title: nameOf(x), cells: cells(x).map(lines) })) });

export const sheetOf = model => ({
  machines: model.machines.map(m => machineSheet(model, m)),
  flows: model.flows.map(f => flowSheet(model, f)),
  rules: model.stages.filter(s => s.systems.length).map(s => table(s.name, nameOf(s), ['規則', '読む物', '与える物'], s.systems, x => [x.reads, x.gives.map(giftText)])),
  actions: table('actions', '操作', ['操作', '受け取る値', '入力'], model.actions, a => [[{ text: a.type, type: a.type }], a.inputs.map(spokenInput)]),
  traits: table('traits', '種類をまたぐ性質', ['性質', '持つフィールド', 'できること', '持っている物'], model.traits, t => [t.fields.map(f => typed(f.label ?? f.name, f.type)), t.actions.map(nameOf), holdersOf(model, t)]),
  types: { id: 'types', title: '何が何を持つか', boxes: model.types.map(t => ({ id: t.name, title: nameOf(t), rows: rowsOf(model, t) })), links: ownership(model).map(e => ({ ...e, lines: [line(counts[e.how])] })) },
});
export const emptyModel = { machines: [], types: [], traits: [], stages: [], flows: [], actions: [], knobs: [] };
