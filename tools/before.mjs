import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { root, Compiler } from './build.mjs';
import { emptyModel } from '../host/shape.js';

const git = (...args) => execFileSync('git', args, { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'pipe'] });
const commitOf = name => { try { return git('rev-parse', '--verify', '--quiet', '--end-of-options', `${name}^{commit}`).trim(); } catch { return null; } };

export function forkPoint(since) {
  const commit = (/^(HEAD|@)/.test(since) ? null : commitOf(`origin/${since}`)) ?? commitOf(since); if (!commit) throw new Error(`比べる相手 ${since} が、Gitにありません`);
  try { return git('merge-base', 'HEAD', commit).trim(); } catch { throw new Error(`${since} と、共通の元がありません`); }
}

export const nameOfCommit = commit => git('log', '-1', '--format=%h %s', commit).trim();

export const gamesAt = commit => git('ls-tree', '-d', '--name-only', '-z', commit, '--', 'games/').split('\0').filter(Boolean).map(d => path.posix.basename(d)).filter(g => sourcesAt(g, commit).length);
const sourcesAt = (game, commit) => git('ls-tree', '-r', '--name-only', '-z', commit, '--', `games/${game}/Game`).split('\0').filter(f => f.endsWith('.lean'));

const read = new Map(); let copies = 0;
export function modelAt(game, commit) {
  const key = `${game} ${commit}`; if (!read.has(key)) read.set(key, readModel(game, commit).catch(e => { read.delete(key); throw e; })); return read.get(key);
}
async function readModel(game, commit) {
  const home = `games/${game}/`, files = sourcesAt(game, commit); if (!files.length) return emptyModel;
  const copy = path.join(root, '.igata/before', `${process.pid}-${++copies}`), compiler = new Compiler(copy);
  try {
    for (const f of files) { const to = path.join(copy, f.slice(home.length)); fs.mkdirSync(path.dirname(to), { recursive: true }); fs.writeFileSync(to, git('show', `${commit}:${f}`)); }
    await compiler.start(); const r = await compiler.check(); if (r.ok) return r.model;
    const [first] = r.notes.filter(n => n.severity === 'error'); throw new Error(`変更前(${commit.slice(0, 7)})の ${game} は、いまのエンジンで型の検査を通らないので、比べられません。${first?.text ?? ''}`);
  } finally { await compiler.stop(); fs.rmSync(copy, { recursive: true, force: true, maxRetries: 5 }); }
}
