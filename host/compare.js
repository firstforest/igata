const same = (_, now) => now;
function merge(before, after, key, both = same) {
  const old = new Map(before.map(x => [key(x), x])), now = new Set(after.map(key));
  const out = after.map(x => old.has(key(x)) ? both(old.get(key(x)), x) : { ...x, mark: 'added' });
  let at = 0;
  for (const x of before) if (now.has(key(x))) at = out.findIndex(y => key(y) === key(x)) + 1; else out.splice(at++, 0, { ...x, mark: 'removed' });
  return out;
}
const byId = x => x.id, byText = x => x.text, byEnds = l => [l.from, l.to, l.how].join(' ');
const marked = xs => xs.some(x => x.mark), changedIf = (is, x) => is ? { ...x, mark: 'changed' } : x;
const titled = (b, a) => b.title === a.title ? a.title : `${b.title} → ${a.title}`;

const box = (b, a) => { const rows = merge(b.rows, a.rows, byText); return changedIf(b.title !== a.title || marked(rows), { ...a, title: titled(b, a), rows }); };
const link = (b, a) => { const lines = merge(b.lines, a.lines, byText); return changedIf(marked(lines), { ...a, lines }); };
const picture = (b, a) => { const boxes = merge(b.boxes, a.boxes, byId, box), links = merge(b.links, a.links, byEnds, link); return changedIf(b.title !== a.title || marked(boxes) || marked(links), { ...a, title: titled(b, a), boxes, links }); };
const row = (b, a) => { const cells = a.cells.map((c, i) => merge(b.cells[i], c, byText)); return changedIf(b.title !== a.title || cells.some(marked), { ...a, title: titled(b, a), cells }); };
const table = (b, a) => { const rows = merge(b.rows, a.rows, byId, row); return changedIf(b.title !== a.title || marked(rows), { ...a, title: titled(b, a), rows }); };

function aroundChanges(p) {
  const near = new Set([...p.boxes.filter(b => b.mark).map(b => b.id), ...p.links.filter(l => l.mark).flatMap(l => [l.from, l.to])]);
  return { ...p, boxes: p.boxes.filter(b => near.has(b.id)), links: p.links.filter(l => near.has(l.from) && near.has(l.to)) };
}

export function compare(before, after) {
  const changed = (list, both) => merge(before[list], after[list], byId, both).filter(x => x.mark);
  const whole = { machines: changed('machines', picture), flows: changed('flows', picture), rules: changed('rules', table), actions: table(before.actions, after.actions), traits: table(before.traits, after.traits), types: aroundChanges(picture(before.types, after.types)) };
  return { ...whole, same: ![...whole.machines, ...whole.flows, ...whole.rules, whole.actions, whole.traits, whole.types].some(x => x.mark) };
}
