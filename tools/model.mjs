import { last, nameOf, counts, ownership, variantName, traitsOf, traitFields, flowParts, sheetOf, anyState, leavesAnyState } from '../host/shape.js';
const id = n => n.replaceAll(/[^A-Za-z0-9]/g, '_');
const safe = s => s.replaceAll(/[<>{}"`]/g, ' ').replaceAll(':', '：');

const cellText = l => (l.type ? `${l.name ? `${l.name}: ` : ''}\`${l.type}\`` : l.text).replaceAll('|', '\\|');
const tableRows = t => [`| ${t.columns.join(' | ')} |`, `|${'---|'.repeat(t.columns.length)}`, ...t.rows.map(r => `| ${r.title}(${last(r.id)}) | ${r.cells.map(c => c.map(cellText).join('<br>')).join(' | ')} |`)];

export function modelMarkdown(model) {
  const sheet = sheetOf(model);
  const out = ['# モデルの図', '', '`Game/` のコードから自動で作っています。手で直さないでください。', '', '## 状態と遷移'];
  for (const m of model.machines) {
    out.push('', `### ${nameOf(m)}(${last(m.name)})`, '', '```mermaid', 'stateDiagram-v2');
    for (const s of m.states) out.push(`  ${id(s.name)} : ${safe(nameOf(s))}`);
    if (leavesAnyState(m)) out.push(`  ${id(m.name)} : ${anyState}`);
    for (const t of m.transitions) for (const to of t.to) out.push(`  ${t.from ? id(t.from) : '[*]'} --> ${to ? id(to) : '[*]'} : ${safe(nameOf(t))}`);
    out.push('```');
  }
  out.push('', '## 操作', '', ...tableRows(sheet.actions), '', '## 種類をまたぐ性質', '', ...tableRows(sheet.traits));
  if (model.flows.length) out.push('', '## 段と規則');
  for (const f of model.flows) {
    const { stages, links } = flowParts(model, f), place = p => p === 'start' ? 'start([始まり])' : p === 'end' ? 'finish([終わり])' : `${id(p)}["${safe(nameOf(stages.find(s => s.name === p)))}"]`;
    out.push('', `### ${nameOf(f)}(${last(f.name)})`, '', '```mermaid', 'flowchart TD', ...links.map(l => `  ${place(l.from)} -- "${safe(l.text)}" --> ${place(l.to)}`), '```');
    for (const r of sheet.rules.filter(r => f.stages.includes(r.id))) out.push('', `#### ${r.title}(${last(r.id)})`, '', ...tableRows(r));
  }
  out.push('', '## 何が何を持つか', '', '```mermaid', 'classDiagram');
  for (const t of model.types) out.push(`  class ${id(t.name)}["${safe(nameOf(t))}"]`);
  for (const e of ownership(model)) out.push(`  ${id(e.from)} ${e.how === 'ref' ? '..>' : '*--'} "${counts[e.how]}" ${id(e.to)}${e.labels.length ? ' : ' + safe(e.labels.join('、')) : ''}`);
  out.push('```', '');
  for (const t of model.types) {
    out.push(`### ${nameOf(t)}(${last(t.name)})`, '');
    const given = traitFields(model, t); if (given.size) out.push(`- 性質: ${traitsOf(model, t).map(nameOf).join('、')}`);
    for (const v of t.variants) {
      if (t.kind === 'choice') out.push(`- ${variantName(model, v)}`);
      else for (const f of v.fields) if (!given.has(f.name)) out.push(`- ${f.proof ? '条件: ' : ''}${f.label ?? f.name}: \`${f.type}\``);
    }
    if (!t.variants.some(v => t.kind === 'choice' || v.fields.length)) out.push('- (中身なし)');
    out.push('');
  }
  return out.join('\n');
}

const signs = { added: '+', removed: '-' }, sides = { added: '＋ ', removed: '－ ' }, colors = { added: '#2da44e', removed: '#cf222e', changed: '#bf8700' };
const under = (outer, x) => signs[outer] ? outer : x.mark;
const diffLine = (mark, depth, text) => `${signs[mark] ?? ' '} ${'  '.repeat(depth)}${text}`;
const heading = x => `${x.title}(${last(x.id)})`;

const boxLines = b => [diffLine(b.mark, 0, heading(b)), ...b.rows.filter(r => signs[under(b.mark, r)]).map(r => diffLine(under(b.mark, r), 1, r.text))];
const rowLines = (t, r) => { const mark = under(t.mark, r); return [diffLine(mark, 0, heading(r)), ...r.cells.flatMap((c, i) => c.filter(l => signs[under(mark, l)]).map(l => diffLine(under(mark, l), 1, `${t.columns[i + 1]}: ${l.text}`)))]; };
const shownByRows = (types, l) => { const owner = types.boxes.find(b => b.id === l.from); return !!signs[owner.mark] || owner.rows.some(r => signs[r.mark] && l.labels.some(name => r.text.startsWith(`${name}: `))); };
const linkLines = (types, l) => l.lines.map(x => diffLine(under(l.mark, x), 0, `${types.boxes.find(b => b.id === l.from).title} ${l.how === 'ref' ? 'が指す' : 'が持つ'} ${types.boxes.find(b => b.id === l.to).title}${l.how === 'ref' ? '' : `(${x.text})`}`));
const block = lines => lines.length ? ['', '```diff', ...lines, '```'] : [];
const tableChanges = t => { const rows = t.mark ? t.rows.filter(r => under(t.mark, r)) : []; return rows.length || !t.renamed ? block(rows.flatMap(r => rowLines(t, r))) : ['', '表示名だけが変わりました。']; };

const edgesOf = p => [...p.boxes.flatMap(b => b.rows.filter(r => r.loop).map(r => ({ from: b.id, to: b.id, mark: under(under(p.mark, b), r), text: r.loop }))),
  ...p.links.flatMap(l => l.lines.map(x => ({ from: l.from, to: l.to, mark: under(under(p.mark, l), x), text: x.text })))];
const redrawn = p => p.mark && (signs[p.mark] || p.renamed || p.boxes.some(b => signs[b.mark] || b.renamed) || edgesOf(p).some(e => signs[e.mark]));

function machineChanges(m) {
  if (!redrawn(m)) return [];
  const states = m.boxes.filter(b => b.kind === 'state'), place = p => p === 'start' || p === 'end' ? '[*]' : id(p), marks = states.map(b => [b, under(m.mark, b)]).filter(([, mark]) => mark);
  return ['', '```mermaid', 'stateDiagram-v2', ...Object.entries(colors).map(([mark, c]) => `  classDef ${mark} stroke:${c},stroke-width:3px`),
    ...states.map(b => `  ${id(b.id)} : ${sides[under(m.mark, b)] ?? ''}${safe(b.title)}`),
    ...edgesOf(m).map(e => `  ${place(e.from)} --> ${place(e.to)} : ${sides[e.mark] ?? ''}${safe(e.text)}`), ...marks.map(([b, mark]) => `  class ${id(b.id)} ${mark}`), '```'];
}
function flowChanges(f) {
  if (!redrawn(f)) return [];
  const edges = edgesOf(f), place = b => b.kind === 'start' ? 'start([始まり])' : b.kind === 'end' ? 'finish([終わり])' : `${id(b.id)}["${sides[under(f.mark, b)] ?? ''}${safe(b.title)}"]`, at = new Map(f.boxes.map(b => [b.id, place(b)]));
  return ['', '```mermaid', 'flowchart TD', ...edges.map(e => `  ${at.get(e.from)} -- "${sides[e.mark] ?? ''}${safe(e.text)}" --> ${at.get(e.to)}`),
    ...edges.flatMap((e, i) => signs[e.mark] ? [`  linkStyle ${i} stroke:${colors[e.mark]},stroke-width:3px`] : []), ...f.boxes.filter(b => !b.kind && under(f.mark, b)).map(b => `  style ${id(b.id)} stroke:${colors[under(f.mark, b)]},stroke-width:3px`), '```'];
}

export function changesMarkdown(changes) {
  if (changes.same) return '図に出る変更はありません。';
  const part = (title, body) => body.length ? [`#### ${title}`, ...body, ''] : [];
  return [
    ...changes.machines.flatMap(m => part(`${heading(m)}の状態と遷移`, machineChanges(m))),
    ...changes.flows.flatMap(f => part(`${heading(f)}の段`, flowChanges(f))),
    ...changes.rules.flatMap(r => part(`${heading(r)}の規則`, tableChanges(r))),
    ...part('操作', tableChanges(changes.actions)), ...part('種類をまたぐ性質', tableChanges(changes.traits)),
    ...part('何が何を持つか', block([...changes.types.boxes.filter(b => b.mark).flatMap(boxLines), ...changes.types.links.filter(l => l.mark && !shownByRows(changes.types, l)).flatMap(l => linkLines(changes.types, l))])),
  ].join('\n').trim();
}
