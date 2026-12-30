import { Screen, W, H } from './gl.js';
import { LONGEST_SIDE } from './pictures.js';

const THUMB = 112, TEMPLATE = 1024, FINEST = 16;
const make = (tag, props = {}, ...inner) => { const e = Object.assign(document.createElement(tag), props); e.append(...inner); return e; };
const pngOf = canvas => new Promise((ok, no) => canvas.toBlob(b => b ? ok(b) : no(new Error('画像にできませんでした')), 'image/png'));

const SIGNATURE = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
const isPng = async file => { const head = new Uint8Array(await file.slice(0, SIGNATURE.length).arrayBuffer()); return SIGNATURE.every((v, i) => head[i] === v); };
async function asPng(file) {
  let image; try { image = await createImageBitmap(file); } catch { throw new Error(`${file.name} を、画像として開けません`); }
  const shrink = Math.min(1, LONGEST_SIDE / Math.max(image.width, image.height)); if (shrink === 1 && await isPng(file)) return file;
  const canvas = make('canvas', { width: Math.max(1, Math.round(image.width * shrink)), height: Math.max(1, Math.round(image.height * shrink)) }), c = canvas.getContext('2d');
  c.imageSmoothingQuality = 'high'; c.drawImage(image, 0, 0, canvas.width, canvas.height); return pngOf(canvas);
}

class Easel {
  #screen = new Screen(document.createElement('canvas'), { seeThrough: true });
  paint({ shapes, box }, ink, dots) {
    const wide = box.right - box.left, tall = box.bottom - box.top, zoom = Math.min(W / wide, H / tall), scale = dots / zoom, screen = this.#screen;
    screen.themes = [ink]; const sixteenths = Math.ceil(W * scale / 16); screen.resize(sixteenths * 16, sixteenths * 9);
    const exact = screen.canvas.width / W * zoom, [x, y] = [(box.left + box.right) / 2, (box.top + box.bottom) / 2];
    screen.draw([7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, x, y, zoom * dots / exact, 0, 0, 0, 0, 0, 0, ...shapes, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
    const made = make('canvas', { width: Math.round(wide * dots), height: Math.round(tall * dots) });
    made.getContext('2d').drawImage(screen.canvas, Math.round((made.width - screen.canvas.width) / 2), Math.round((made.height - screen.canvas.height) / 2)); return made;
  }
}

export class Gallery {
  #easel; #shown; #cards = new Map();
  constructor({ box, change, save, report }) {
    Object.assign(this, { box, change, save, report });
    for (const kind of ['dragover', 'drop']) addEventListener(kind, e => { if (e.dataTransfer?.types.includes('Files')) e.preventDefault(); });
  }

  show(pictures, samples, ink) {
    const news = JSON.stringify([pictures, samples.map(s => s && [...s.shapes]), ink]); if (news === this.#shown) return;
    this.box.hidden = !pictures.length; if (!pictures.length) { this.#shown = news; return; } this.#easel ??= new Easel();
    this.box.replaceChildren(make('h2', { textContent: '絵' }), make('p', { className: 'hint', textContent: '変えたい絵に、画像をドロップします。' }), make('div', { className: 'pictures' }, ...pictures.map((p, i) => this.#card(p, samples[i], ink)))); this.#shown = news;
  }

  #card(picture, sample, ink) {
    const { name, label, url } = picture, drawn = sample?.box && this.#easel.paint(sample, ink, Math.min(4, THUMB / Math.max(sample.box.right - sample.box.left, sample.box.bottom - sample.box.top)));
    const file = make('input', { type: 'file', accept: 'image/*', hidden: true }), pick = make('button', { className: 'canvas', title: `画像を選ぶ(${name}.png)` }, url ? make('img', { src: url, alt: '' }) : drawn ?? '');
    pick.setAttribute('aria-label', `${label}の画像を選ぶ`); pick.onclick = () => file.click();
    const template = make('button', { textContent: '下絵', title: 'いまの図形を、同じ大きさの透明なPNGで保存する。上から描いて、ここへドロップする', disabled: !drawn }); template.onclick = () => this.#attempt(async () => this.save(await this.#template(sample, ink), `${name}.png`));
    const back = make('button', { textContent: '戻す', title: '画像をやめて、図形に戻す。画像は pictures/old/ に残る', hidden: !url }); back.onclick = () => this.#attempt(() => this.change('/no-picture', name));
    const card = make('div', { className: 'picture' }, pick, make('span', { textContent: label }), make('div', {}, template, back), file), take = given => given && this.#attempt(async () => this.change('/picture', name, await asPng(given)));
    file.onchange = () => { take(file.files[0]); file.value = ''; };
    card.ondragenter = card.ondragover = e => { e.preventDefault(); card.classList.add('over'); }; card.ondragleave = e => { if (!card.contains(e.relatedTarget)) card.classList.remove('over'); };
    card.ondrop = e => { e.preventDefault(); card.classList.remove('over'); const [given] = e.dataTransfer.files; if (given) take(given); else this.report('画像のファイルをドロップします'); };
    return card;
  }
  #template(sample, ink) { const { left, top, right, bottom } = sample.box; return pngOf(this.#easel.paint(sample, ink, Math.max(2, Math.min(FINEST, Math.floor(TEMPLATE / 2 / Math.max(right - left, bottom - top)) * 2)))); }
  async #attempt(f) { try { await f(); this.report(null); } catch (e) { this.report(String(e.message ?? e)); } }
}
