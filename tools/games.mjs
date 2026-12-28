import fs from 'node:fs';
import path from 'node:path';
import { root } from './build.mjs';

const home = path.join(root, 'games');
export const inGame = (game, ...p) => path.join(home, game, ...p);
export const inRoot = file => path.relative(root, file).replaceAll('\\', '/');
export const games = () => fs.readdirSync(home).filter(g => fs.existsSync(inGame(g, 'Game')));

export function chooseGame(name) {
  const all = games(); if (all.includes(name)) return name;
  if (!name && all.length === 1) return all[0];
  throw new Error(`${name ? `ゲーム ${name} は無い。` : ''}--game で選ぶ: ${all.join('、')}`);
}

export const gameHolding = file => file && games().find(g => path.resolve(file).startsWith(inGame(g) + path.sep));

export function tests(game) {
  const dir = inGame(game, 'Test'); if (!fs.existsSync(dir)) return [];
  return fs.readdirSync(dir, { recursive: true }).filter(f => f.endsWith('.lean')).sort().map(f => fs.readFileSync(path.join(dir, f), 'utf8'));
}

const engine = () => ['igata.mjs', 'Igata.lean', ...['Igata', 'host', 'tools'].flatMap(d => fs.readdirSync(path.join(root, d)).map(f => `${d}/${f}`))]
  .filter(f => /\.(lean|m?js|html|css)$/.test(f) && !f.endsWith('.min.js'));

export function crossings() {
  const names = new RegExp(`games/(${games().join('|')})\\b`);
  return engine().flatMap(f => fs.readFileSync(path.join(root, f), 'utf8').split('\n').flatMap((line, i) => {
    const imported = f.endsWith('.lean') && line.match(/^(?:public |meta )*import (?:all )?(\S+)/)?.[1];
    const bad = imported && !/^(Igata|Inside|Gives|Serve|Lean|Init|Std)(\.|$)/.test(imported) ? `${imported} を読み込んでいる` : line.match(names) ? `ゲーム ${line.match(names)[1]} を名指ししている` : null;
    return bad ? [`${f}:${i + 1} エンジンが${bad}`] : [];
  }));
}
