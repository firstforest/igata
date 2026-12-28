import fs from 'node:fs';
import path from 'node:path';
import { root } from './build.mjs';
import { inGame } from './games.mjs';

const dir = path.join(root, 'dist'), host = f => path.join(root, 'host', f);
const shared = ['core.js', 'gl.js', 'audio.js', 'main.js', 'palette.js', 'film.js', 'mp4.js', 'style.css', 'model.css', 'model.js', 'shape.js', 'compare.js', 'dagre.min.js', 'dagre.LICENSE.txt'];
const escaped = text => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('"', '&quot;');
const write = (name, data) => fs.writeFileSync(path.join(dir, name), data);

function swap(html, from, to) {
  if (!html.includes(from)) throw new Error(`host/ のページに ${from} がありません`);
  return html.replace(from, () => to);
}
const page = (file, title, data) => {
  const [[key, value]] = Object.entries(data), html = fs.readFileSync(host(file), 'utf8').replace(/<title>.*?<\/title>/, () => `<title>${escaped(title)}</title>`);
  return swap(html, '<script', `<script>window.${key} = ${JSON.stringify(value).replaceAll('<', '\\u003c')}</script>\n<script`);
};

function introOf(game) {
  const file = inGame(game, 'README.md'), [heading, about = ''] = fs.existsSync(file) ? fs.readFileSync(file, 'utf8').split(/\r?\n\s*\r?\n/) : [];
  return { title: heading?.match(/^# (.+)/)?.[1] ?? game, about };
}

function writeShared() {
  fs.mkdirSync(dir, { recursive: true });
  for (const f of shared) fs.copyFileSync(host(f), path.join(dir, f));
  fs.copyFileSync(path.join(root, 'runtime/rt.wasm'), path.join(dir, 'runtime.wasm'));
}

function writeGame(p, { model, wasm }) {
  const { title } = introOf(p.game);
  write(wasm, p.read(p.state.code.whole));
  write(model, page('model.html', `${title} モデルの図`, { IGATA_MODEL: p.model }));
  const first = { game: p.game, code: { whole: wasm, patches: [] }, runtime: 'runtime.wasm', knobs: p.model.knobs, palette: p.model.palette, tuning: p.tuning, fingerprint: p.state.fingerprint };
  return swap(page('index.html', title, { IGATA: first }), 'href="model.html"', `href="${model}"`);
}

export function distGame(p, about) {
  writeShared();
  const play = writeGame(p, { model: 'model.html', wasm: 'game.wasm' });
  write('index.html', about ? swap(play, '</title>', `</title>\n<meta name="claude:search" content="${escaped(about)}">`) : play);
  return dir;
}

export async function distAll(games, build) {
  writeShared();
  for (const game of games) {
    const play = writeGame(await build(game), { model: `${game}-model.html`, wasm: `${game}.wasm` });
    write(`${game}.html`, swap(play, '<nav>', '<nav><a href="./">ほかのゲーム</a><br>'));
  }
  const cards = games.map(game => ({ game, ...introOf(game) })).map(({ game, title, about }) => `<li><a href="${game}.html"><b>${escaped(title)}</b><span>${escaped(about)}</span></a></li>`);
  write('index.html', swap(fs.readFileSync(host('games.html'), 'utf8'), '<ul></ul>', `<ul>\n${cards.join('\n')}\n</ul>`));
  return dir;
}
