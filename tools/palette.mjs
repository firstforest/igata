import fs from 'node:fs';
import path from 'node:path';
import { inGame, inRoot } from './games.mjs';

const hex = v => `0x${v.toString(16).padStart(6, '0')}`;
const isColor = v => Number.isInteger(v) && v >= 0 && v <= 0xffffff;
const indentOf = line => line.match(/^ */)[0].length;

function openPalette(game) {
  const home = inGame(game, 'Game');
  for (const f of fs.readdirSync(home).filter(f => f.endsWith('.lean'))) {
    const file = path.join(home, f), text = fs.readFileSync(file, 'utf8'), lines = text.split(/\r?\n/), top = lines.findIndex(l => /^themes\s/.test(l));
    if (top >= 0) return { file, lines, top, save: () => fs.writeFileSync(file, lines.join(text.includes('\r\n') ? '\r\n' : '\n')) };
  }
  throw new Error('`themes` を書いたファイルがありません');
}

function rowsOf({ file, lines, top }) {
  const rows = [];
  for (let i = top + 1; i < lines.length && (!lines[i].trim() || indentOf(lines[i])); i++) {
    const name = lines[i].match(/^\s+(?:\/--.*-\/\s*)?(\S+) where\s*$/)?.[1], color = lines[i].match(/^\s+(\S+) := (0x[0-9a-fA-F]+|\d+)\s*$/);
    if (name) rows.push({ name, colors: new Map(), last: i });
    else if (color && rows.length) { rows.at(-1).colors.set(color[1], i); rows.at(-1).last = i; }
    else if (lines[i].trim() && !/^\s+\/--.*-\/\s*$/.test(lines[i])) throw new Error(`${inRoot(file)}:${i + 1} を読めないので、書き換えません。「名前 where」か「役割 := 0xrrggbb」だけの行にします`);
  }
  return rows;
}

export function recolor(game, { theme, colors }) {
  const open = openPalette(game), row = rowsOf(open).find(r => r.name === theme); if (!row) throw new Error(`${inRoot(open.file)} に、テーマ ${theme} がありません`);
  for (const [role, value] of Object.entries(colors)) {
    const at = row.colors.get(role); if (at === undefined || !isColor(value)) throw new Error(`${theme} の ${role} を書き換えられません`);
    open.lines[at] = open.lines[at].replace(/:= .*/, () => `:= ${hex(value)}`);
  }
  open.save();
}

export function addTheme(game, { label, colors }) {
  if (typeof label !== 'string' || !/^[^\r\n]+$/.test(label.trim()) || /-\/|\/-|。/.test(label)) throw new Error('テーマの名前は1行で、「-/」「/-」「。」を入れずに書きます');
  if (!Object.entries(colors).every(([role, value]) => /^[^\s:]+$/.test(role) && isColor(value))) throw new Error('色を読めません');
  const open = openPalette(game), rows = rowsOf(open); if (!rows.length) throw new Error(`${inRoot(open.file)} に、テーマがありません`);
  let n = rows.length + 1; while (rows.some(r => r.name === `theme${n}`)) n++;
  open.lines.splice(rows.at(-1).last + 1, 0, `  /-- ${label.trim()} -/`, `  theme${n} where`, ...Object.entries(colors).map(([role, value]) => `    ${role} := ${hex(value)}`));
  open.save(); return `theme${n}`;
}
