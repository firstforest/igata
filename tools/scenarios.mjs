const scenarioOrDeclaration = '^[ \\t]*(\\{ name := .*)$\n^([a-z@#].*)$';
export const diffOptions = ['-c', `diff.lean.xfuncname=${scenarioOrDeclaration}`, 'diff', '--no-color', '--no-ext-diff', '-U0', '-b', '--ignore-blank-lines'];

const startsNew = /^[-+]\s*(?:\{ name := |(?:private |partial )*(?:import|open|def|abbrev|structure|inductive|instance)\b)/;
const onlyAdds = lines => lines.every(l => l.startsWith('+')) && startsNew.test(lines[0]) && !lines.some(l => /\/-(?!-)/.test(l));

const onlyRemoves = lines => lines.every(l => l.startsWith('-'));
const blocks = lines => lines.reduce((all, l) => (startsNew.test(l) || !all.length ? all.push([l]) : all.at(-1).push(l), all), []);
const contents = block => block.map(l => l.slice(1).trim()).join('\n').replace(/[,\]\s]+$/, '');

export function rewrittenMarkdown(diff) {
  const [, ...hunks] = diff.split(/^@@ [^@]*@@ ?/m).map(h => h.replace(/\ndiff --git [^]*$/, '').trimEnd().split('\n'));
  const changes = hunks.map(([within, ...lines]) => ({ within, lines: lines.filter(l => /^[-+]./.test(l)) })).filter(({ lines }) => lines.length);
  const added = new Set(changes.filter(({ lines }) => onlyAdds(lines)).flatMap(({ lines }) => blocks(lines).map(contents)));
  const withoutMoved = lines => onlyRemoves(lines) ? blocks(lines).filter(b => !startsNew.test(b[0]) || !added.has(contents(b))).flat() : lines;
  const shown = changes.filter(({ lines }) => !onlyAdds(lines)).map(({ within, lines }) => ({ within, lines: withoutMoved(lines) })).filter(({ lines }) => lines.length)
    .map(({ within, lines }) => ({ within: startsNew.test(lines[0]) ? '' : within, lines }));
  if (!shown.length) return '削除または変更したテストシナリオはありません。';
  const body = shown.flatMap(({ within, lines }, i) => [within === shown[i - 1]?.within ? '' : `@@ ${within || '見出しごと'}`, ...lines]).filter(Boolean);
  return ['#### 削除または変更したテストシナリオ', '', '```diff', ...body, '```'].join('\n');
}
