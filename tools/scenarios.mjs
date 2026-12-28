const opening = /^ *\{ name := s?"(.*?)"/;
const setting = /^(?:import|open|namespace|section|end|variable|set_option)\b/, goesOn = /^[|\])}]/;
const topLevel = /^(?:@\[[^\]]*\] *)?(?:private |partial |protected )*(?:def|abbrev|structure|inductive|instance|theorem|macro|syntax)\b\s*([^\s:({\[]*)/;

const inCode = /"(?:\\[^]|[^"\\])*"|'(?:\\.|[^\\'\n])'|\/-|--[^\n]*|[^]/y, inComment = /\/-|-\/|[^]/y;
function withoutComments(text) {
  let out = '', depth = 0;
  for (let at = 0; at < text.length;) {
    const next = depth ? inComment : inCode; next.lastIndex = at; const [token] = next.exec(text); at += token.length;
    if (token === '/-') depth++; else if (depth) { if (token === '-/') depth--; else if (token === '\n') out += token; } else if (!token.startsWith('--')) out += token;
  }
  return out;
}

function partsOf(sources) {
  const parts = new Map(); let key;
  const open = name => { let n = 1; key = name; while (parts.has(key)) key = `${name}(${++n}つ目)`; parts.set(key, []); };
  for (const text of sources) {
    key = undefined;
    for (const line of withoutComments(text).split(/\r?\n/)) {
      if (setting.test(line)) { key = undefined; continue; }
      const scenario = line.match(opening), other = line.match(topLevel);
      if (scenario) open(`「${scenario[1]}」`); else if (other) open(`\`${other[1] || line.trim()}\``);
      else if (/^\S/.test(line) && !goesOn.test(line)) open(`\`${line.trim()}\``);
      if (key && line.trim()) parts.get(key).push(line.trimEnd());
    }
  }
  return parts;
}

const bare = line => line.trim().replace(/\s*[\],}]+$/, '');

function lineChanges(before, after) {
  const same = (i, j) => bare(before[i]) === bare(after[j]);
  const common = Array.from({ length: before.length + 1 }, () => new Uint32Array(after.length + 1));
  for (let i = before.length - 1; i >= 0; i--) for (let j = after.length - 1; j >= 0; j--) common[i][j] = same(i, j) ? common[i + 1][j + 1] + 1 : Math.max(common[i + 1][j], common[i][j + 1]);
  const out = [];
  for (let i = 0, j = 0; i < before.length || j < after.length;) {
    if (i < before.length && j < after.length && same(i, j)) { i++; j++; }
    else if (j >= after.length || i < before.length && common[i + 1][j] >= common[i][j + 1]) out.push(`-${before[i++]}`);
    else out.push(`+${after[j++]}`);
  }
  return out;
}

export function rewritten(before, after) {
  const old = partsOf(before), now = partsOf(after);
  return [...old].flatMap(([name, lines]) => {
    if (!now.has(name)) return [{ name, gone: true, lines: lines.map(l => `-${l}`) }];
    const changes = lineChanges(lines, now.get(name));
    return changes.length ? [{ name, gone: false, lines: changes }] : [];
  });
}

export function rewrittenMarkdown(list) {
  if (!list.length) return '消したり書き換えたりした筋書きはありません。';
  return ['#### 消したり書き換えたりした筋書き', ...list.flatMap(({ name, gone, lines }) => ['', `${name}${gone ? 'を消した' : 'を書き換えた'}`, '```diff', ...lines, '```'])].join('\n');
}
