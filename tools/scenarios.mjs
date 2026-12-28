const scenarioOrDeclaration = '^[ \\t]*(\\{ name := .*)$\n^([a-z@#].*)$';
export const diffOptions = ['-c', `diff.lean.xfuncname=${scenarioOrDeclaration}`, 'diff', '--no-color', '--no-ext-diff', '-U0', '-b', '--ignore-blank-lines'];

const startsNew = /^[-+]\s*(?:\{ name := |(?:private |partial )*(?:import|open|def|abbrev|structure|inductive|instance)\b)/;
const onlyAdds = lines => lines.every(l => l.startsWith('+')) && startsNew.test(lines[0]) && !lines.some(l => /\/-(?!-)/.test(l));

const contents = lines => lines.map(l => l.slice(1).trim()).join('\n');

export function rewrittenMarkdown(diff) {
  const [, ...hunks] = diff.split(/^@@ [^@]*@@ ?/m).map(h => h.replace(/\ndiff --git [^]*$/, '').trimEnd().split('\n'));
  const changes = hunks.map(([within, ...lines]) => ({ within, lines: lines.filter(l => /^[-+]./.test(l)) })).filter(({ lines }) => lines.length);
  const added = changes.filter(({ lines }) => onlyAdds(lines)).map(({ lines }) => contents(lines));
  const movedAway = lines => lines.every(l => l.startsWith('-')) && added.some(a => a.includes(contents(lines)));
  const shown = changes.filter(({ lines }) => !onlyAdds(lines) && !movedAway(lines)).map(({ within, lines }) => ({ within: startsNew.test(lines[0]) ? '' : within, lines }));
  if (!shown.length) return '消したり書き換えたりした筋書きはありません。';
  const body = shown.flatMap(({ within, lines }, i) => [within === shown[i - 1]?.within ? '' : `@@ ${within || '見出しごと'}`, ...lines]).filter(Boolean);
  return ['#### 消したり書き換えたりした筋書き', '', '```diff', ...body, '```'].join('\n');
}
