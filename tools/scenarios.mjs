const scenarioOrDeclaration = '^[ \\t]*(\\{ name := .*)$\n^([a-z@#].*)$';
export const diffOptions = ['-c', `diff.lean.xfuncname=${scenarioOrDeclaration}`, 'diff', '--no-color', '--no-ext-diff', '-U0', '-w', '--ignore-blank-lines'];

const startsNew = /^\+\s*(?:\{ name := |(?:private |partial )*(?:import|open|def|abbrev|structure|inductive|instance)\b)/;
const onlyAdds = lines => lines.every(l => l.startsWith('+')) && startsNew.test(lines[0]) && !lines.some(l => /\/-(?!-)/.test(l));

export function rewrittenMarkdown(diff) {
  const [, ...hunks] = diff.split(/^@@ [^@]*@@ ?/m).map(h => h.replace(/\ndiff --git [^]*$/, '').trimEnd().split('\n'));
  const shown = hunks.map(([within, ...lines]) => ({ within, lines: lines.filter(l => /^[-+]./.test(l)) })).filter(({ lines }) => lines.length && !onlyAdds(lines));
  if (!shown.length) return '消したり書き換えたりした筋書きはありません。';
  const body = shown.flatMap(({ within, lines }, i) => [...(within && within !== shown[i - 1]?.within ? [`@@ ${within}`] : []), ...lines]);
  return ['#### 消したり書き換えたりした筋書き', '', '```diff', ...body, '```'].join('\n');
}
