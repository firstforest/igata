const GAP = 24, SMALLEST = 256, LARGEST = 2048;
export const LONGEST_SIDE = LARGEST - GAP * 2;

function shelve(images, side) {
  const places = new Map(); let x = GAP, y = GAP, row = 0, layer = 0;
  for (const image of [...images].sort((a, b) => b.height - a.height)) {
    if (x + image.width + GAP > side) { x = GAP; y += row + GAP; row = 0; }
    if (y + image.height + GAP > side) { layer++; x = y = GAP; row = 0; }
    places.set(image, { x, y, layer }); x += image.width + GAP; row = Math.max(row, image.height);
  }
  return { places, layers: layer + 1 };
}

function gather(images) {
  const widest = Math.max(...images.map(i => Math.max(i.width, i.height))) + GAP * 2;
  let side = SMALLEST, shelves; do shelves = side >= widest && shelve(images, side); while ((!shelves || shelves.layers > 1) && side < LARGEST && (side *= 2));
  const { places, layers } = shelves, sheets = Array.from({ length: layers }, () => Object.assign(document.createElement('canvas'), { width: side, height: side }));
  for (const [image, { x, y, layer }] of places) sheets[layer].getContext('2d').drawImage(image, x, y);
  return { sheets, frameOf: image => { const { x, y, layer } = places.get(image); return { layer, u0: x / side, v0: y / side, u1: (x + image.width) / side, v1: (y + image.height) / side, aspect: image.width / image.height }; } };
}

export class Album {
  #opened = new Map();
  constructor(read) { this.read = read; }
  async #open({ url }) { return this.#opened.get(url) ?? createImageBitmap(new Blob([await this.read(url)], { type: 'image/png' })); }
  async gather(pictures) {
    const listed = pictures.filter(p => p.url), tried = await Promise.allSettled(listed.map(p => this.#open(p)));
    const broken = listed.filter((_, i) => tried[i].status === 'rejected').map(p => `「${p.label}」の画像 ${p.name}.png を開けません。PNGで保存し直します`);
    this.#opened = new Map(listed.flatMap((p, i) => tried[i].status === 'fulfilled' ? [[p.url, tried[i].value]] : [])); if (!this.#opened.size) return { album: { sheets: [], frames: [] }, broken };
    let gathered; try { gathered = gather([...this.#opened.values()]); } catch (e) { return { album: { sheets: [], frames: [] }, broken: [...broken, `画像を並べられません。枚数か大きさを減らします。${e.message}`] }; }
    const { sheets, frameOf } = gathered; return { album: { sheets, frames: pictures.map(p => this.#opened.has(p.url) ? frameOf(this.#opened.get(p.url)) : null) }, broken };
  }
}

const CELL = 10, BOX = 0, POLYGON = 1, TEXT = 2;
export function samplesOf(gallery) {
  const samples = []; for (let i = 0, next; i < gallery.length; i = next) { next = i + CELL + gallery[i + 7]; samples[gallery[i + 6]] = gallery.subarray(i + CELL, next); }
  return samples;
}

function edges(cells, i) {
  const [kind, x, y, w, h, turn, round] = cells.subarray(i, i + CELL), c = Math.abs(Math.cos(turn)), s = Math.abs(Math.sin(turn));
  if (kind === BOX) { const r = Math.min(round, w, h), a = c * (w - r) + s * (h - r) + r, b = s * (w - r) + c * (h - r) + r; return [[x - a, y - b], [x + a, y + b]]; }
  if (kind === POLYGON) return Array.from({ length: round }, (_, k) => turn + k * 2 * Math.PI / round).map(t => [x + w * Math.cos(t), y + w * Math.sin(t)]);
  if (kind === TEXT) return [[x - w * h * turn / 2, y - w * 0.7], [x + w * h * (1 - turn / 2), y + w * 0.7]];
  return [];
}
export function boxOf(cells) {
  const points = []; for (let i = 0; i < cells.length; i += CELL) { points.push(...edges(cells, i)); if (cells[i] === TEXT) i += Math.ceil(cells[i + 4] / CELL) * CELL; }
  const xs = points.map(p => p[0]), ys = points.map(p => p[1]), slack = 1e-3;
  const box = points.length && { left: Math.floor(Math.min(...xs) + slack), top: Math.floor(Math.min(...ys) + slack), right: Math.ceil(Math.max(...xs) - slack), bottom: Math.ceil(Math.max(...ys) - slack) };
  return box && box.right > box.left && box.bottom > box.top ? box : null;
}
