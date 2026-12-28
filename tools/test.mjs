import fs from 'node:fs';
import path from 'node:path';
import { root } from './build.mjs';
import { inGame, inRoot } from './games.mjs';
import { Runtime, Session, held as heldBy, tuningValues } from '../host/core.js';

const HOLD_DIRECTION = 0.35, TAP_OTHERS = 0.03;

function* fumble(seed, actions) {
  const has = signal => c => c.signals.some(s => s.startsWith(signal)), touch = heldBy(actions, new Set(['Pointer'])), pointed = actions.some(has('Pointer')) ? [touch] : [];
  const lasting = c => c.kind === 'hold' || has('Arrow')(c), steering = [...actions.filter(lasting).map(c => c.bit), ...pointed], others = [touch, ...actions.filter(c => !lasting(c) && !has('Pointer')(c)).map(c => c.bit)];
  let s = Math.imul(seed, 0x9E3779B1) >>> 0;
  const random = () => { s = (s + 0x6D2B79F5) >>> 0; let t = Math.imul(s ^ s >>> 15, s | 1); t ^= t + Math.imul(t ^ t >>> 7, t | 61); return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  for (; ;) {
    let held = 0; for (const b of steering) if (random() < HOLD_DIRECTION) held |= b;
    const x = Math.floor(random() * 961), y = Math.floor(random() * 541);
    for (let n = 5 + Math.floor(random() * 60); n > 0; n--) { let tap = 0; for (const b of others) if (random() < TAP_OTHERS) tap |= b; yield { held: held | tap, x, y }; }
  }
}

export async function test(p, { replay, seed, plays, ticks, log = console.log }) {
  const said = [], rt = await Runtime.load(fs.readFileSync(path.join(root, 'runtime/rt.wasm')), l => said.push(l)), s = new Session(rt);
  const values = tuningValues(p.model.knobs, p.tuning);
  await s.load(p.state.code, p.read, p.state.fingerprint, replay ? values : tuningValues(p.model.knobs));
  let at = 0, bad = 0, crashed = false;
  const attempt = f => {
    said.length = 0;
    try { const r = f(); if (!said.length) return r; crashed = true; return `警告が出た\t${said[0]}`; } catch (e) { crashed = true; return `計算が止まった\t${said[0] ?? e.message ?? 'Leanの中の失敗(範囲の外の取り出しなど)'}`; }
  };

  const stepAndFindBroken = input => {
    const before = s.state; at = s.tick + 1; s.game.retain(before);
    const broken = attempt(() => { s.step(input); return rt.string(s.game.broken(before, s.state)); });
    if (!crashed) s.game.release(before); return broken;
  };
  const tell = (broken, tick) => { const [name, how] = broken.split('\t'); log(`✗ ${name}\n    ${tick}ステップ目: ${how}`); };

  if (replay) {
    s.open(replay); while (!s.live) { const broken = stepAndFindBroken(); if (broken) { tell(broken, at); return false; } }
    log(`✓ 記録の${s.tick}ステップで、条件はすべて成り立ちました`); return true;
  }

  let count = 0;
  for (; !crashed; count++) {
    const r = attempt(() => rt.string(s.game.scenario(count))); if (!r) break;
    if (crashed) { bad++; log(`✗ ${count + 1}番目のテストシナリオ\n    ${r.replace('\t', ': ')}`); break; }
    const [mark, name, tick, ...how] = r.split('\t');
    if (mark === 'ok') log(`✓ ${name}`); else { bad++; log(`✗ ${name}\n    ${tick}ステップ目: ${how.join(' ')}`); }
  }

  s.mustTune(values);
  const first = new Map(); let total = 0;
  for (let k = 0; k < plays && !crashed; k++) {
    s.fresh(seed + k); const inputs = fumble(seed + k, s.actions);
    while (s.tick < ticks) {
      const broken = stepAndFindBroken(inputs.next().value); total++; if (!broken) continue;
      const name = broken.split('\t')[0], known = first.get(name);
      if (!known || at < known.tick) first.set(name, { broken, tick: at, record: s.save() });
      break;
    }
    if (!crashed && s.saves) {
      const left = s.toSave(); s.fresh(seed + k, left);
      if (s.toSave() !== left) { bad++; log(`✗ セーブデータを読み直しても同じ値になる\n    シード ${seed + k}: ${left} が ${s.toSave()} になった`); break; }
    }
  }
  const dir = inGame(p.game, 'replays');
  for (const { broken, tick, record } of first.values()) {
    bad++; tell(broken, tick); fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, `broken-${record.seed}.json`); fs.writeFileSync(file, JSON.stringify(record)); log(`    修正後の確認: mise igata test ${inRoot(file)}`);
  }
  if (!first.size && total) log(`✓ ランダムな操作で${plays}回、計${total}ステップ遊んでも、条件はすべて成り立ちました`);
  log(bad ? `${bad}個、失敗しました${crashed ? '。途中で失敗したので、残りは確認していません' : ''}` : `テストシナリオ${count}個と、常に成り立つべき条件を確認しました`);
  return !bad;
}
