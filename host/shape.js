// モデルの図に共通の読み替え。画面とMarkdownの両方で使う。
export const last = n => n.split('.').at(-1);
export const nameOf = x => x.label ?? last(x.name);
export const counts = { one: '1', maybe: '0..1', many: '*', crowd: '*', ref: '指す' };

/** 型どうしの「持つ」と「指す」。参照は、名簿つきの群れが1種類だけなら、その中身へ線を引く。 */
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
/** 選択肢の見出し。状態をまとめた型では、中の状態の名前を使う。 */
export const variantName = (model, v) => v.label ?? (v.fields.length === 1 && v.fields[0].holds.length === 1 ? model.types.find(t => t.name === v.fields[0].holds[0][0])?.label : null) ?? v.name;
/** その型が持つ性質。 */
export const traitsOf = (model, t) => (t.traits ?? []).map(n => model.traits.find(x => x.name === n));
/** 性質として図に出すので、箱の中では省く欄。 */
export const traitFields = (model, t) => new Set(traitsOf(model, t).flatMap(x => x.fields.map(f => f.name)));
/** その性質を持つ型の名前。状態なら「敵の生存」のように、どの状態の集まりかも書く。 */
export const holdersOf = (model, trait) => model.types.filter(t => t.traits?.includes(trait.name)).map(t => {
  const m = model.machines.find(m => m.states.some(s => s.name === t.name)); return m ? `${nameOf(m)}の${nameOf(t)}` : nameOf(t);
});
