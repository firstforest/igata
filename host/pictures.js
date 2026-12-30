const GAP = 32, SMALLEST = 256, LARGEST = 8192;

function shelve(images, side) {
  const places = new Map(); let x = GAP, y = GAP, row = 0;
  for (const image of [...images].sort((a, b) => b.height - a.height)) {
    if (x + image.width + GAP > side) { x = GAP; y += row + GAP; row = 0; }
    if (x + image.width + GAP > side || y + image.height + GAP > side) return null;
    places.set(image, { x, y }); x += image.width + GAP; row = Math.max(row, image.height);
  }
  return places;
}

function gather(images) {
  let side = SMALLEST, places; while (!(places = shelve(images, side))) if ((side *= 2) > LARGEST) throw new Error(`画像が大きすぎて、合わせて${LARGEST}×${LARGEST}ピクセルに収まりません`);
  const sheet = Object.assign(document.createElement('canvas'), { width: side, height: side }), c = sheet.getContext('2d');
  for (const [image, { x, y }] of places) c.drawImage(image, x, y);
  return { sheet, frameOf: image => { const { x, y } = places.get(image); return { u0: x / side, v0: y / side, u1: (x + image.width) / side, v1: (y + image.height) / side, aspect: image.width / image.height }; } };
}

export class Album {
  #opened = new Map();
  constructor(read) { this.read = read; }
  async #open({ url }) { return this.#opened.get(url) ?? createImageBitmap(new Blob([await this.read(url)], { type: 'image/png' })); }
  async gather(pictures) {
    const listed = pictures.filter(p => p.url), tried = await Promise.allSettled(listed.map(p => this.#open(p)));
    const broken = listed.filter((_, i) => tried[i].status === 'rejected').map(p => `「${p.label}」の画像 ${p.name}.png を開けません。PNGで保存し直します`);
    this.#opened = new Map(listed.flatMap((p, i) => tried[i].status === 'fulfilled' ? [[p.url, tried[i].value]] : [])); if (!this.#opened.size) return { album: { sheet: null, frames: [] }, broken };
    const { sheet, frameOf } = gather(new Set(this.#opened.values()));
    return { album: { sheet, frames: pictures.map(p => this.#opened.has(p.url) ? frameOf(this.#opened.get(p.url)) : null) }, broken };
  }
}
