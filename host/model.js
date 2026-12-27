import { last, sheetOf } from './shape.js';
import { compare } from './compare.js';
const NS = 'http://www.w3.org/2000/svg', pen = document.createElement('canvas').getContext('2d');
const el = (n, a = {}, ...kids) => { const e = document.createElementNS(NS, n); for (const k in a) e.setAttribute(k, a[k]); e.append(...kids); return e; };
const wide = (s, size = 13) => { pen.font = `600 ${size}px system-ui, "Yu Gothic UI", "Hiragino Sans", sans-serif`; return pen.measureText(s).width; };
const LINE = 19;

const inked = x => x.mark ? ` ${x.mark}` : '';
function picture({ boxes, links }, dir) {
  const g = new dagre.graphlib.Graph({ multigraph: true }); g.setGraph({ rankdir: dir, nodesep: 26, ranksep: 46, marginx: 14, marginy: 14 }); g.setDefaultEdgeLabel(() => ({}));
  for (const b of boxes) {
    if (b.kind === 'start' || b.kind === 'end') { g.setNode(b.id, { ...b, width: 18, height: 18 }); continue; }
    const w = Math.max(70, wide(b.title), ...b.rows.map(r => wide(r.text, 12))) + 28; g.setNode(b.id, { ...b, width: w, height: 30 + b.rows.length * LINE + (b.rows.length ? 6 : 0) });
  }
  links.forEach((l, i) => { const { lines } = l; g.setEdge(l.from, l.to, { ...l, width: lines.length ? Math.max(...lines.map(s => wide(s.text, 12))) + 8 : 0, height: lines.length * 16, labelpos: 'c' }, 'e' + i); });
  dagre.layout(g); const { width, height } = g.graph(), svg = el('svg', { width, height, viewBox: `0 0 ${width} ${height}` });
  const key = Math.random().toString(36).slice(2), marker = (id, d, at, fill) => el('marker', { id: id + key, viewBox: '0 0 12 12', refX: at, refY: 6, markerWidth: 9, markerHeight: 9, orient: 'auto' }, el('path', { d, fill }));
  svg.append(el('defs', {}, marker('to', 'M1 1L11 6L1 11z', 10, '#7d8bb0'), marker('ref', 'M1 1L11 6L1 11z', 10, '#ffd166'), marker('own', 'M0 6L6 2L12 6L6 10z', 0, '#7d8bb0')));
  for (const k of g.edges()) {
    const e = g.edge(k), p = e.points; let d = `M${p[0].x} ${p[0].y}`;
    for (let i = 1; i < p.length - 1; i++) { const m = { x: (p[i].x + p[i + 1].x) / 2, y: (p[i].y + p[i + 1].y) / 2 }; d += `Q${p[i].x} ${p[i].y} ${i === p.length - 2 ? p[i + 1].x : m.x} ${i === p.length - 2 ? p[i + 1].y : m.y}`; }
    if (p.length === 2) d += `L${p[1].x} ${p[1].y}`;
    const path = el('path', { d, class: 'line ' + (e.how === 'ref' ? 'ref' : ''), 'marker-end': `url(#${e.how === 'ref' ? 'ref' : 'to'}${key})` }); if (e.how && e.how !== 'ref') path.setAttribute('marker-start', `url(#own${key})`);
    const group = el('g', { 'data-ends': `${k.v} ${k.w}`, class: inked(e) }, path);
    if (e.lines.length) { const t = el('g', { class: 'tag on' }, el('rect', { x: e.x - e.width / 2, y: e.y - e.height / 2, width: e.width, height: e.height })); e.lines.forEach((s, i) => t.append(el('text', { x: e.x, y: e.y - e.height / 2 + 12 + i * 16, 'text-anchor': 'middle', class: inked(s) }, s.text))); group.append(t); }
    svg.append(group);
  }
  for (const n of g.nodes()) {
    const b = g.node(n), x = b.x - b.width / 2, y = b.y - b.height / 2;
    if (b.kind === 'start') { svg.append(el('g', {}, el('circle', { cx: b.x, cy: b.y, r: 7, class: 'dot' }))); continue; }
    if (b.kind === 'end') { svg.append(el('g', {}, el('circle', { cx: b.x, cy: b.y, r: 8, class: 'end' }), el('circle', { cx: b.x, cy: b.y, r: 4, class: 'dot' }))); continue; }
    const group = el('g', { class: (b.kind ?? '') + inked(b), 'data-node': n }, el('rect', { x, y, width: b.width, height: b.height, rx: b.kind === 'state' ? 14 : 5, class: 'box' }), el('text', { x: b.x, y: y + 20, 'text-anchor': 'middle', class: 'name' }, b.title));
    if (b.rows.length) group.append(el('path', { d: `M${x} ${y + 30}H${x + b.width}`, class: 'line' }));
    b.rows.forEach((r, i) => group.append(el('text', { x: x + 14, y: y + 46 + i * LINE, class: (r.style ?? 'soft') + inked(r) }, r.text))); svg.append(group);
  }
  return svg;
}

const html = (tag, props = {}, ...kids) => { const e = Object.assign(document.createElement(tag), props); e.append(...kids); return e; };
const titled = (x, ...body) => html('section', { className: inked(x) }, html('h3', {}, x.title, html('small', {}, ' ' + last(x.id))), ...body);
const table = ({ columns, rows, mark }) => html('div', { className: 'table' + inked({ mark }) }, html('table', {}, html('thead', {}, html('tr', {}, ...columns.map(c => html('th', {}, c)))),
  html('tbody', {}, ...rows.map(r => html('tr', { className: inked(r) }, html('th', {}, r.title), ...r.cells.map(c => html('td', {}, ...c.map(l => html('div', { className: inked(l) }, l.text)))))))));

function typePicture(types) {
  const svg = picture(types, 'LR'), groups = [...svg.children]; svg.addEventListener('pointerover', e => {
    const n = e.target.closest('[data-node]')?.dataset.node; svg.classList.toggle('focus', !!n); if (!n) return; const near = new Set([n]);
    for (const g of groups) { const ends = g.dataset?.ends?.split(' '); if (!ends) continue; const on = ends.includes(n); g.classList.toggle('on', on); if (on) ends.forEach(x => near.add(x)); }
    for (const g of groups) if (g.dataset?.node) g.classList.toggle('on', near.has(g.dataset.node));
  });
  return svg;
}

const chapter = (id, ...body) => { document.getElementById(id).replaceChildren(...body); document.getElementById(id).closest('article').hidden = !body.length; };
function show(sheet) {
  chapter('machines', ...sheet.machines.map(m => titled(m, picture(m, 'LR'))));
  chapter('flows', ...sheet.flows.map(f => titled(f, picture(f, 'TB'))), ...sheet.rules.map(r => titled(r, table(r))));
  for (const [id, t] of [['inputs', sheet.actions], ['traits', sheet.traits]]) chapter(id, ...t.rows.length ? [table(t)] : []);
  chapter('types', ...sheet.types.boxes.length ? [typePicture(sheet.types)] : []);
  document.body.dataset.shown = '';
}
const changedRows = t => ({ ...t, rows: t.mark === 'changed' ? t.rows.filter(r => r.mark) : t.mark ? t.rows : [] });
const changesOnly = c => ({ ...c, rules: c.rules.map(changedRows), actions: changedRows(c.actions), traits: changedRows(c.traits) });

const since = new URLSearchParams(location.search).get('since'), said = document.getElementById('said');
document.body.classList.toggle('comparing', since !== null); document.getElementById('since').value = since || 'main';
const json = async url => { const r = await fetch(url), j = await r.json(); if (!r.ok) throw new Error(j.error); return j; };
const before = since !== null && json(`/model-before.json?since=${encodeURIComponent(since)}`);
async function load() {
  const now = await json('/model.json'); if (!now.machines) { said.textContent = 'いまのコードに型エラーがあるので、図を出せません。'; document.body.dataset.shown = ''; return; }
  said.textContent = ''; if (!before) return show(sheetOf(now));
  said.textContent = '変更前のコードを読んでいます。';
  try {
    const { model, commit } = await before, changes = compare(sheetOf(model), sheetOf(now));
    said.textContent = `${since} から分かれた所(${commit})と、いまのコードを比べています。${changes.same ? '図に出る変更はありません。' : '変わった所だけを出しています。'}`; show(changesOnly(changes));
  } catch (e) { said.textContent = String(e.message ?? e); document.body.dataset.shown = ''; }
}
if (window.IGATA_MODEL) { document.getElementById('compare').hidden = true; show(sheetOf(window.IGATA_MODEL)); }
else { load(); new EventSource('/events').onmessage = e => { const m = JSON.parse(e.data); if (m.kind === 'code' && (!m.quiet || m.model)) load(); }; }
