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
  const stages = new Map(model.stages.map(s => [s.name, s])), from = new Map(flow.takes.map(t => [t, 'start'])), links = [];
  for (const s of flow.steps) { for (const t of s.takes) links.push({ from: from.get(t), to: s.stage, text: t }); from.set(s.gives, s.stage); }
  for (const t of flow.returns) links.push({ from: from.get(t), to: 'end', text: t });
  return { stages: flow.steps.map(s => stages.get(s.stage)), links };
}
