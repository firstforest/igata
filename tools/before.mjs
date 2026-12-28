import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { root, Compiler } from './build.mjs';
import { emptyModel } from '../host/shape.js';

const git = (...args) => execFileSync('git', args, { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'pipe'] });
const commitOf = name => { try { return git('rev-parse', '--verify', '--quiet', '--end-of-options', `${name}^{commit}`).trim(); } catch { return null; } };

const currentBranch = () => { try { return git('symbolic-ref', '--short', '--quiet', 'HEAD').trim(); } catch { return null; } };
const isAncestor = (a, b) => { try { git('merge-base', '--is-ancestor', a, b); return true; } catch { return false; } };

export function forkPoint(since) {
  const own = currentBranch() === since;
  const commits = [own && commitOf(`origin/${since}`) ? null : commitOf(since), /^(HEAD|@)/.test(since) ? null : commitOf(`origin/${since}`)].filter(Boolean); if (!commits.length) throw new Error(`比べる相手 ${since} が、Gitにありません`);
  const forks = commits.flatMap(c => { try { return [git('merge-base', 'HEAD', c).trim()]; } catch { return []; } }); if (!forks.length) throw new Error(`${since} と、共通の元がありません`);
  return forks.reduce((a, b) => isAncestor(a, b) ? b : a);
}

export const nameOfCommit = commit => git('log', '-1', '--format=%h %s', commit).trim();

export const gamesAt = commit => git('ls-tree', '-d', '--name-only', '-z', commit, '--', 'games/').split('\0').filter(Boolean).map(d => path.posix.basename(d)).filter(g => sourcesAt(g, commit).length);
const leanAt = (commit, dir) => git('ls-tree', '-r', '--name-only', '-z', commit, '--', dir).split('\0').filter(f => f.endsWith('.lean'));
const sourcesAt = (game, commit) => leanAt(commit, `games/${game}/Game`);
export const testsAt = (game, commit) => leanAt(commit, `games/${game}/Test`).map(f => git('show', `${commit}:${f}`));

const oneNameForAllGoals = /^ *(\/--[^\n]*?-\/)\n( *(?:transition|entry) [^\n]* : )(\w+(?: \| \w+)+)(?= :=)/gm;
const nameEachGoal = text => text.replace(oneNameForAllGoals, (_, name, head, goals) => head + goals.split(' | ').map(goal => `${name} ${goal}`).join(' | '));

const read = new Map(); let copies = 0;
export function modelAt(game, commit) {
  const key = `${game} ${commit}`; if (!read.has(key)) read.set(key, readModel(game, commit).catch(e => { read.delete(key); throw e; })); return read.get(key);
}
async function readModel(game, commit) {
  const home = `games/${game}/`, files = sourcesAt(game, commit); if (!files.length) return emptyModel;
  const copy = path.join(root, '.igata/before', `${process.pid}-${++copies}`), compiler = new Compiler(copy);
  try {
    for (const f of files) { const to = path.join(copy, f.slice(home.length)); fs.mkdirSync(path.dirname(to), { recursive: true }); fs.writeFileSync(to, nameEachGoal(git('show', `${commit}:${f}`))); }
    await compiler.start(); const r = await compiler.check(); if (r.ok) return r.model;
    const [first] = r.notes.filter(n => n.severity === 'error'); throw new Error(`変更前(${commit.slice(0, 7)})の ${game} は、いまのエンジンで型の検査を通らないので、比べられません。${first?.text ?? ''}`);
  } finally { await compiler.stop(); fs.rmSync(copy, { recursive: true, force: true, maxRetries: 5 }); }
}
