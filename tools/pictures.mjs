import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { inGame, inRoot } from './games.mjs';
import { LONGEST_SIDE } from '../host/pictures.js';

export const homeOfPictures = game => inGame(game, 'pictures');
const imageFile = /\.(png|jpe?g|webp|gif|bmp)$/i;
const isWholePng = b => b.subarray(0, 8).toString('latin1') === '\x89PNG\r\n\x1a\n' && b.includes('IEND');
const fits = b => b.readUInt32BE(16) <= LONGEST_SIDE && b.readUInt32BE(20) <= LONGEST_SIDE;

export function picturesOnDisk(game) {
  const home = homeOfPictures(game); if (!fs.existsSync(home)) return [];
  return fs.readdirSync(home).filter(f => imageFile.test(f)).sort().map(file => {
    const bytes = fs.readFileSync(path.join(home, file)), name = file.normalize('NFC').replace(/\.png$/, ''), whole = isWholePng(bytes);
    return { file, name, bytes, whole, usable: whole && fits(bytes), url: `/pictures/${createHash('sha256').update(bytes).digest('hex').slice(0, 16)}.png` };
  });
}

export function matchPictures(game, declared, onDisk) {
  const at = file => inRoot(path.join(homeOfPictures(game), file)), names = declared.map(d => d.name);
  const pictures = declared.map(d => { const found = onDisk.find(p => p.name === d.name); return { ...d, url: found?.usable ? found.url : null }; });
  const problems = [
    ...onDisk.map(p => p.name === p.file ? `${at(p.file)} は使えません。PNGで保存し、拡張子を小文字の .png にします`
      : !names.includes(p.name) ? `${at(p.file)} は、\`pictures\` に名前がありません。${names.length ? `使える名前: ${names.join('、')}` : ''}`
      : !p.whole ? `${at(p.file)} を読めません。PNGで保存し直します`
      : !p.usable ? `${at(p.file)} が大きすぎます。縦も横も${LONGEST_SIDE}ピクセルまでにします` : null).filter(Boolean),
  ];
  return { pictures, pictureProblem: problems.length ? problems.join('\n') : undefined };
}

const setAside = (game, name) => {
  const file = path.join(homeOfPictures(game), `${name}.png`); if (!fs.existsSync(file)) return;
  const aside = path.join(homeOfPictures(game), 'old'), mark = createHash('sha256').update(fs.readFileSync(file)).digest('hex').slice(0, 8); fs.mkdirSync(aside, { recursive: true }); fs.renameSync(file, path.join(aside, `${name}-${mark}.png`));
};
function mustBeListed(names, name) { if (!names.includes(name)) throw new Error(`${name} という絵は、\`pictures\` にありません`); }

export function replacePicture(game, names, name, bytes) {
  mustBeListed(names, name); if (!isWholePng(bytes) || !fits(bytes)) throw new Error(`縦も横も${LONGEST_SIDE}ピクセルまでのPNGにします`);
  setAside(game, name); fs.mkdirSync(homeOfPictures(game), { recursive: true }); fs.writeFileSync(path.join(homeOfPictures(game), `${name}.png`), bytes);
}
export function removePicture(game, names, name) { mustBeListed(names, name); setAside(game, name); }
