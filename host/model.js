import { last, nameOf, counts, ownership, variantName, traitsOf, traitFields, holdersOf, flowParts } from './shape.js';
const NS = 'http://www.w3.org/2000/svg', pen = document.createElement('canvas').getContext('2d');
const el = (n, a = {}, ...kids) => { const e = document.createElementNS(NS, n); for (const k in a) e.setAttribute(k, a[k]); e.append(...kids); return e; };
const wide = (s, size = 13) => { pen.font = `600 ${size}px system-ui, "Yu Gothic UI", "Hiragino Sans", sans-serif`; return pen.measureText(s).width; };
const LINE = 19;

function picture(boxes, links, dir) {
  const g = new dagre.graphlib.Graph({ multigraph: true }); g.setGraph({ rankdir: dir, nodesep: 26, ranksep: 46, marginx: 14, marginy: 14 }); g.setDefaultEdgeLabel(() => ({}));
  for (const b of boxes) {
    if (b.kind === 'start' || b.kind === 'end') { g.setNode(b.id, { ...b, width: 18, height: 18 }); continue; }
    const w = Math.max(70, wide(b.title), ...b.rows.map(r => wide(r.text, 12))) + 28; g.setNode(b.id, { ...b, width: w, height: 30 + b.rows.length * LINE + (b.rows.length ? 6 : 0) });
  }
  links.forEach((l, i) => { const lines = l.text ? l.text.split('\n') : []; g.setEdge(l.from, l.to, { ...l, lines, width: lines.length ? Math.max(...lines.map(s => wide(s, 12))) + 8 : 0, height: lines.length * 16, labelpos: 'c' }, 'e' + i); });
  dagre.layout(g); const { width, height } = g.graph(), svg = el('svg', { width, height, viewBox: `0 0 ${width} ${height}` });
  const key = Math.random().toString(36).slice(2), marker = (id, d, at, fill) => el('marker', { id: id + key, viewBox: '0 0 12 12', refX: at, refY: 6, markerWidth: 9, markerHeight: 9, orient: 'auto' }, el('path', { d, fill }));
  svg.append(el('defs', {}, marker('to', 'M1 1L11 6L1 11z', 10, '#7d8bb0'), marker('ref', 'M1 1L11 6L1 11z', 10, '#ffd166'), marker('own', 'M0 6L6 2L12 6L6 10z', 0, '#7d8bb0')));
  for (const k of g.edges()) {
    const e = g.edge(k), p = e.points; let d = `M${p[0].x} ${p[0].y}`;
    for (let i = 1; i < p.length - 1; i++) { const m = { x: (p[i].x + p[i + 1].x) / 2, y: (p[i].y + p[i + 1].y) / 2 }; d += `Q${p[i].x} ${p[i].y} ${i === p.length - 2 ? p[i + 1].x : m.x} ${i === p.length - 2 ? p[i + 1].y : m.y}`; }
    if (p.length === 2) d += `L${p[1].x} ${p[1].y}`;
    const path = el('path', { d, class: 'line ' + (e.how === 'ref' ? 'ref' : ''), 'marker-end': `url(#${e.how === 'ref' ? 'ref' : 'to'}${key})` }); if (e.how && e.how !== 'ref') path.setAttribute('marker-start', `url(#own${key})`);
    const group = el('g', { 'data-ends': `${k.v} ${k.w}` }, path);
    if (e.lines.length) { const t = el('g', { class: 'tag on' }, el('rect', { x: e.x - e.width / 2, y: e.y - e.height / 2, width: e.width, height: e.height })); e.lines.forEach((s, i) => t.append(el('text', { x: e.x, y: e.y - e.height / 2 + 12 + i * 16, 'text-anchor': 'middle' }, s))); group.append(t); }
    svg.append(group);
  }
  for (const n of g.nodes()) {
    const b = g.node(n), x = b.x - b.width / 2, y = b.y - b.height / 2;
    if (b.kind === 'start') { svg.append(el('g', {}, el('circle', { cx: b.x, cy: b.y, r: 7, class: 'dot' }))); continue; }
    if (b.kind === 'end') { svg.append(el('g', {}, el('circle', { cx: b.x, cy: b.y, r: 8, class: 'end' }), el('circle', { cx: b.x, cy: b.y, r: 4, class: 'dot' }))); continue; }
    const group = el('g', { class: b.kind ?? '', 'data-node': n }, el('rect', { x, y, width: b.width, height: b.height, rx: b.kind === 'state' ? 14 : 5, class: 'box' }), el('text', { x: b.x, y: y + 20, 'text-anchor': 'middle', class: 'name' }, b.title));
    if (b.rows.length) group.append(el('path', { d: `M${x} ${y + 30}H${x + b.width}`, class: 'line' }));
    b.rows.forEach((r, i) => group.append(el('text', { x: x + 14, y: y + 46 + i * LINE, class: r.style ?? 'soft' }, r.text))); svg.append(group);
  }
  return svg;
}

const rowsOf = (model, t) => t.kind === 'choice' ? t.variants.map(v => ({ text: '・' + variantName(model, v) }))
  : [...traitsOf(model, t).map(x => ({ text: `◇ ${nameOf(x)}`, style: 'trait' })), ...t.variants[0].fields.filter(f => !traitFields(model, t).has(f.name)).map(f => f.proof ? { text: `条件: ${f.label ?? f.name}`, style: 'proof' } : { text: `${f.label ?? f.name}: ${f.type}` })];

function machine(model, m) {
  const boxes = [], links = new Map(), types = new Map(model.types.map(t => [t.name, t]));
  const link = (from, to, text) => { const k = from + ' ' + to; if (links.has(k)) links.get(k).text += '\n' + text; else links.set(k, { from, to, text }); };
  if (m.transitions.some(t => !t.from)) boxes.push({ id: 'start', kind: 'start' });
  for (const s of m.states) {
    const own = m.transitions.filter(t => t.from === s.name && t.to.includes(s.name)).map(nameOf), t = types.get(s.name);
    boxes.push({ id: s.name, title: nameOf(s), kind: 'state', rows: [...(t ? rowsOf(model, t) : []), ...own.map(n => ({ text: `↻ ${n}`, style: 'on' }))] });
  }
  if (m.transitions.some(t => t.to.includes(null))) boxes.push({ id: 'end', kind: 'end' });
  for (const t of m.transitions) for (const to of t.to) if (to !== t.from) link(t.from ?? 'start', to ?? 'end', nameOf(t));
  return picture(boxes, [...links.values()], 'LR');
}

function flow(model, f) {
  const { stages, links } = flowParts(model, f), rows = s => s.systems.map(x => ({ text: `・${nameOf(x)}: ${x.reads.join('、')}` }));
  return picture([{ id: 'start', kind: 'start' }, ...stages.map(s => ({ id: s.name, title: nameOf(s), rows: rows(s) })), { id: 'end', kind: 'end' }], links, 'TB');
}

const titled = (x, body) => { const s = document.createElement('section'), h = document.createElement('h3'), k = document.createElement('small'); k.textContent = ' ' + last(x.name); h.append(nameOf(x), k); s.append(h, body); return s; };

function show(model) {
  if (!model.machines) return;
  document.getElementById('flows').replaceChildren(...model.flows.map(f => titled(f, flow(model, f))));
  document.getElementById('machines').replaceChildren(...model.machines.map(m => titled(m, machine(model, m))));
  const cell = (tag, lines) => { const e = document.createElement(tag); e.append(...lines.flatMap(l => { const d = document.createElement('div'); d.textContent = l; return d; })); return e; };
  document.getElementById('traits').replaceChildren(...model.traits.map(t => {
    const r = document.createElement('tr');
    r.append(cell('th', [nameOf(t)]), cell('td', t.fields.map(f => `${f.label ?? f.name}: ${f.type}`)), cell('td', t.actions.map(nameOf)), cell('td', holdersOf(model, t))); return r;
  }));
  const svg = picture(model.types.map(t => ({ id: t.name, title: nameOf(t), rows: rowsOf(model, t) })),
    ownership(model).map(e => ({ ...e, text: `${e.how === 'ref' ? '指す' : counts[e.how]}` })), 'LR');
  const groups = [...svg.children]; svg.addEventListener('pointerover', e => {
    const n = e.target.closest('[data-node]')?.dataset.node; svg.classList.toggle('focus', !!n); if (!n) return; const near = new Set([n]);
    for (const g of groups) { const ends = g.dataset?.ends?.split(' '); if (!ends) continue; const on = ends.includes(n); g.classList.toggle('on', on); if (on) ends.forEach(x => near.add(x)); }
    for (const g of groups) if (g.dataset?.node) g.classList.toggle('on', near.has(g.dataset.node));
  });
  document.getElementById('types').replaceChildren(svg);
}
const load = async () => show(await (await fetch('/model.json')).json());
if (window.IGATA_MODEL) show(window.IGATA_MODEL); else { load(); new EventSource('/events').onmessage = e => { const m = JSON.parse(e.data); if (m.kind === 'code' && (!m.quiet || m.model)) load(); }; }
