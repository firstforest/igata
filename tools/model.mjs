import { last, nameOf, counts, ownership, variantName, traitsOf, traitFields, holdersOf, flowParts } from '../host/shape.js';
const id = n => n.replaceAll(/[^A-Za-z0-9]/g, '_');
const safe = s => s.replaceAll(/[<>{}"`]/g, ' ').replaceAll(':', '：');

export function modelMarkdown(model) {
  const out = ['# モデルの図', '', '`Game/` のコードから自動で作っています。手で直さないでください。', '', '## 状態と遷移'];
  for (const m of model.machines) {
    out.push('', `### ${nameOf(m)}(${last(m.name)})`, '', '```mermaid', 'stateDiagram-v2');
    for (const s of m.states) out.push(`  ${id(s.name)} : ${safe(nameOf(s))}`);
    for (const t of m.transitions) for (const to of t.to) out.push(`  ${t.from ? id(t.from) : '[*]'} --> ${to ? id(to) : '[*]'} : ${safe(nameOf(t))}`);
    out.push('```');
  }
  out.push('', '## 種類をまたぐ性質', '', '| 性質 | 持つ欄 | できること | 持っている物 |', '|---|---|---|---|');
  for (const t of model.traits) out.push(`| ${nameOf(t)}(${last(t.name)}) | ${t.fields.map(f => `${f.label ?? f.name}: \`${f.type}\``).join('<br>')} | ${t.actions.map(nameOf).join('<br>')} | ${holdersOf(model, t).join('<br>')} |`);
  if (model.flows.length) out.push('', '## 段と規則');
  for (const f of model.flows) {
    const { stages, links } = flowParts(model, f), place = p => p === 'start' ? 'start([始まり])' : p === 'end' ? 'finish([終わり])' : `${id(p)}["${safe(nameOf(stages.find(s => s.name === p)))}"]`;
    out.push('', `### ${nameOf(f)}(${last(f.name)})`, '', '```mermaid', 'flowchart TD', ...links.map(l => `  ${place(l.from)} -- "${safe(l.text)}" --> ${place(l.to)}`), '```');
    for (const g of stages.filter(g => g.systems.length)) {
      out.push('', `#### ${nameOf(g)}(${last(g.name)})`, '', '| 規則 | 読む物 |', '|---|---|');
      for (const s of g.systems) out.push(`| ${nameOf(s)}(${last(s.name)}) | ${s.reads.join('、')} |`);
    }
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
