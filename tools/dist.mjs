import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { root } from './build.mjs';
import { inGame, thumbnailOf } from './games.mjs';

const dir = path.join(root, 'dist'), host = f => path.join(root, 'host', f);
const shared = ['core.js', 'gl.js', 'audio.js', 'main.js', 'palette.js', 'pictures.js', 'gallery.js', 'film.js', 'mp4.js', 'style.css', 'model.css', 'model.js', 'shape.js', 'compare.js', 'dagre.min.js', 'dagre.LICENSE.txt'];
const escaped = text => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('"', '&quot;');
const digest = (...parts) => parts.reduce((h, d) => h.update(d), createHash('sha256')).digest('hex').slice(0, 12);
const write = (name, data) => fs.writeFileSync(path.join(dir, name), data);

function swap(html, from, to) {
  if (!html.includes(from)) throw new Error(`host/ のページに ${from} がありません`);
  return html.replace(from, () => to);
}
const pageFrom = (file, scripts) => fs.readFileSync(host(file), 'utf8').replace(/(href|src)="([^"]+)"/g, (whole, attribute, to) => shared.includes(to) ? `${attribute}="${scripts}${to}"` : whole);
const page = (file, scripts, title, data) => {
  const [[key, value]] = Object.entries(data), html = pageFrom(file, scripts).replace(/<title>.*?<\/title>/, () => `<title>${escaped(title)}</title>`);
  return swap(html, '<script', `<script>window.${key} = ${JSON.stringify(value).replaceAll('<', '\\u003c')}</script>\n<script`);
};

function introOf(game) {
  const file = inGame(game, 'README.md'), [heading, about = ''] = fs.existsSync(file) ? fs.readFileSync(file, 'utf8').split(/\r?\n\s*\r?\n/) : [];
  return { title: heading?.match(/^# (.+)/)?.[1] ?? game, about };
}

const runtime = () => fs.readFileSync(path.join(root, 'runtime/rt.wasm'));
const fixedNames = { scripts: '', wasm: name => `${name}.wasm` };
const namesByContent = { scripts: `host-${digest(...shared.map(f => fs.readFileSync(host(f))))}/`, wasm: (name, data) => `${name}-${digest(data)}.wasm` };

function writeShared({ scripts, wasm }) {
  fs.mkdirSync(path.join(dir, scripts), { recursive: true });
  for (const f of shared) fs.copyFileSync(host(f), path.join(dir, scripts, f));
  const data = runtime(), name = wasm('runtime', data); write(name, data); return name;
}

function writeGame(p, { scripts, runtime, wasm, play, model }) {
  const { title } = introOf(p.game);
  write(wasm, p.read(p.state.code.whole));
  write(model, swap(page('model.html', scripts, `${title} モデルの図`, { IGATA_MODEL: p.model }), 'href="index.html"', `href="${play}"`));
  const pictures = p.state.pictures.map(({ url, ...picture }) => { if (!url) return { ...picture, url }; const data = p.readPicture(url), name = `picture-${digest(data)}.png`; write(name, data); return { ...picture, url: name }; });
  const first = { game: p.game, pictures, code: { whole: wasm, patches: [] }, runtime, knobs: p.model.knobs, palette: p.model.palette, tuning: p.tuning, fingerprint: p.state.fingerprint };
  return swap(page('index.html', scripts, title, { IGATA: first }), 'href="model.html"', `href="${model}"`);
}

function thumbnailTag(game) {
  const file = thumbnailOf(game); if (!fs.existsSync(file)) return '';
  const data = fs.readFileSync(file), name = `${game}-${digest(data)}.png`; write(name, data); return `<img src="${name}" alt="">`;
}

export function distGame(p, about) {
  const { scripts, wasm } = fixedNames, runtime = writeShared(fixedNames), play = 'index.html';
  const html = writeGame(p, { scripts, runtime, wasm: wasm('game'), play, model: 'model.html' });
  write(play, about ? swap(html, '</title>', `</title>\n<meta name="claude:search" content="${escaped(about)}">`) : html);
  return dir;
}

export async function distAll(games, build) {
  const { scripts, wasm } = namesByContent, runtime = writeShared(namesByContent);
  for (const game of games) {
    const p = await build(game), play = `${game}.html`;
    const html = writeGame(p, { scripts, runtime, wasm: wasm(game, p.read(p.state.code.whole)), play, model: `${game}-model.html` });
    write(play, swap(html, '<nav>', '<nav><a href="./">ほかのゲーム</a><br>'));
  }
  const cards = games.map(game => ({ game, ...introOf(game) })).map(({ game, title, about }) => `<li><a href="${game}.html">${thumbnailTag(game)}<b>${escaped(title)}</b><span>${escaped(about)}</span></a></li>`);
  write('index.html', swap(pageFrom('games.html', scripts), '<ul></ul>', `<ul>\n${cards.join('\n')}\n</ul>`));
  return dir;
}
