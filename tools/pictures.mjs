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
    ...declared.filter(d => !d.orShapes && !onDisk.some(p => p.name === d.name)).map(d => `「${d.label}」の画像 ${at(`${d.name}.png`)} がありません`),
    ...onDisk.map(p => p.name === p.file ? `${at(p.file)} は使えません。PNGで保存し、拡張子を小文字の .png にします`
      : !names.includes(p.name) ? `${at(p.file)} は、\`pictures\` に名前がありません。${names.length ? `使える名前: ${names.join('、')}` : ''}`
      : !p.whole ? `${at(p.file)} を読めません。PNGで保存し直します`
      : !p.usable ? `${at(p.file)} が大きすぎます。縦も横も${LONGEST_SIDE}ピクセルまでにします` : null).filter(Boolean),
  ];
  return { pictures, pictureProblem: problems.length ? problems.join('\n') : undefined };
}
