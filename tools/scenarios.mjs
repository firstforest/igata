const opening = /^ *\{ name := (?:s!)?"(.*?)"/;
const setting = /^(?:import|open|namespace|section|end|variable|set_option)\b(?!.*\bin$)/;
const declaration = /^(?:@\[[^\]]*\] *)?(?:(?:private|protected|partial|noncomputable|unsafe|local|scoped) +)*(?:(?:def|abbrev|structure|inductive|class|instance|theorem|example|macro|macro_rules|syntax|elab|notation|deriving|mutual)\b\s*([^\s:({\[]*)|#[a-z]\w*|@\[)/;

const tokenInCode = /r(#*)"[^]*?"\1|[a-z]+!"|"(?:\\[^]|[^"\\])*"|[\p{L}_][\p{L}\p{N}_'?!]*?(?=!"|[^\p{L}\p{N}_'?!]|$)|'(?:\\.[^']*|[^\\'\n])'|\/-|--[^\n]*|[^]/uy, tokenInInterpolation = /\\[^]|[^]/uy, tokenInComment = /\/-|-\/|[^]/uy;
const outside = '宣言の外';
function withoutComments(text) {
  let out = '', at = 0;
  const take = kind => { kind.lastIndex = at; const [token] = kind.exec(text); at += token.length; return token; };
  const comment = () => { for (let depth = 1; depth && at < text.length;) { const t = take(tokenInComment); if (t === '/-') depth++; else if (t === '-/') depth--; else if (t === '\n') out += t; } };
  const interpolation = () => { while (at < text.length) { const t = take(tokenInInterpolation); out += t; if (t === '"') return; if (t === '{') code(true); } };
  const code = nested => {
    for (let braces = 0; at < text.length;) {
      const t = take(tokenInCode);
      if (t === '/-') { comment(); out += ' '; continue; }
      if (t.startsWith('--')) continue;
      out += t;
      if (/^[a-z]+!"$/.test(t)) interpolation(); else if (t === '{') braces++; else if (t === '}' && nested && !braces--) return;
    }
  };
  code(false); return out;
}

function partsOf(sources) {
  const parts = new Map(); let key;
  const open = name => { if (name === outside && parts.has(name)) { key = name; return; } let n = 1; key = name; while (parts.has(key)) key = `${name}(${++n}つ目)`; parts.set(key, []); };
  for (const text of sources) {
    open(outside);
    for (const line of withoutComments(text).split(/\r?\n/).filter(l => l.trim())) {
      const scenario = line.match(opening), declared = line.trim().match(declaration);
      if (scenario) open(`「${scenario[1]}」`); else if (declared) open(`\`${declared[1] || line.trim()}\``); else if (setting.test(line.trim())) open(outside);
      parts.get(key).push(line.trimEnd());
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
