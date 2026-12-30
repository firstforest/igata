import { Runtime, Session, held, tuningValues, withinRange } from './core.js';
import { Screen, W, H } from './gl.js';
import { Speaker } from './audio.js';
import { spokenInput } from './shape.js';
import { Wardrobe } from './palette.js';
import { Album, boxOf, samplesOf } from './pictures.js';
import { Gallery } from './gallery.js';
import { film, SIZE } from './film.js';

const $ = id => document.getElementById(id), canvas = $('canvas'), query = new URLSearchParams(location.search);
const STEP = 1000 / 60, screen = new Screen(canvas), speaker = new Speaker();
let session, knobs = [], changed = {}, paused = false, loop = null, crashed = false, info = {};

function fit() {
  const r = $('stage').getBoundingClientRect(), k = Math.min(r.width / W, r.height / H), dpr = devicePixelRatio || 1;
  canvas.style.width = W * k + 'px'; canvas.style.height = H * k + 'px'; screen.resize(Math.round(W * k * dpr), Math.round(H * k * dpr)); if (session?.state) paint();
}
if (query.has('shot')) screen.resize(W, H); else new ResizeObserver(fit).observe($('stage'));

const down = new Set(), tapped = new Set(), lifted = new Set(), again = new Set(), touching = new Set(); let lastRead = new Set(), touchDown = null, touchedBefore = false, leading = null, byMouse = false, mouseOver = false; const forgetTaps = () => { tapped.clear(); lifted.clear(); again.clear(); touchDown = null; }, tap = s => { tapped.add(s); if (lifted.has(s)) again.add(s); }; let pointer = { x: W / 2, y: H / 2 };
const typing = e => e.target instanceof HTMLSelectElement || e.target instanceof HTMLInputElement && e.target.type !== 'range';
const beforeOtherListeners = { capture: true };
addEventListener('keydown', e => {
  speaker.wakeOnUserGesture(); if (typing(e) || e.ctrlKey || e.metaKey) return;
  const code = e.code.replace('Numpad', 'Digit');
  if (session?.actions.some(c => c.signals.includes(code))) { if (!e.repeat) { stopSwipe(); tap(code); down.add(code); } if (e.target === document.body || e.target === canvas || e.code.startsWith('Arrow')) e.preventDefault(); return; }
  const act = { KeyP: 'toggle', Comma: 'prev', Period: 'next', KeyB: 'back', KeyL: 'loop' }[e.code]; if (act && !e.repeat || act === 'prev' || act === 'next') $(act).click();
}, beforeOtherListeners);
addEventListener('keyup', e => { const code = e.code.replace('Numpad', 'Digit'); if (down.delete(code)) lifted.add(code); }, beforeOtherListeners); addEventListener('blur', () => { down.clear(); grips.clear(); touching.clear(); leading = null; });
const aim = e => { const r = canvas.getBoundingClientRect(); pointer = { x: (e.clientX - r.left) / r.width * W, y: (e.clientY - r.top) / r.height * H }; };
const grips = new Map(), STICK_LENGTH = 14, SWIPE_LENGTH = 24;
function drag(e) {
  const grip = grips.get(e.pointerId); if (!grip || grip.right) return; const x = e.clientX - grip.x, y = e.clientY - grip.y, a = Math.abs(x), b = Math.abs(y), across = x > 0 ? 'Right' : 'Left', along = y > 0 ? 'Down' : 'Up';
  if (!grip.swiped && Math.hypot(x, y) >= SWIPE_LENGTH) { grip.swiped = true; tapped.add(`Swipe${a > b ? across : along}`); }
  grip.signals = !grip.finger || Math.hypot(x, y) < STICK_LENGTH ? [] : [...a > b * 0.41 ? [`Drag${across}`] : [], ...b > a * 0.41 ? [`Drag${along}`] : []];
}
const stopSwipe = () => { for (const grip of grips.values()) grip.swiped = true; };
const usesRightSide = () => session?.actions.some(a => a.signals.includes('RightSide'));
function takeGrip(e) {
  if (screen.overPressArea(pointer)) return;
  const finger = e.pointerType === 'touch', right = finger && pointer.x > W / 2 && usesRightSide(), signals = right ? ['RightSide'] : [];
  grips.set(e.pointerId, { x: e.clientX, y: e.clientY, finger, right, swiped: false, signals }); for (const s of signals) tap(s);
}
const press = { Pointer(e) { byMouse = e.pointerType === 'mouse'; touching.add(e.pointerId); leading = e.pointerId; touchDown = { ...pointer }; for (const s of byMouse ? ['Pointer', 'LeftButton'] : ['Pointer']) { down.add(s); tapped.add(s); } takeGrip(e); }, RightButton() { down.add('RightButton'); tapped.add('RightButton'); } };
const lift = { Pointer(e) { touching.delete(e.pointerId); if (leading === e.pointerId) leading = null; const letGo = grips.get(e.pointerId)?.signals ?? []; grips.delete(e.pointerId); for (const s of letGo) if (![...grips.values()].some(g => g.signals.includes(s))) lifted.add(s); if (!touching.size) down.delete('Pointer'); if (e.pointerType === 'mouse') down.delete('LeftButton'); }, RightButton() { down.delete('RightButton'); } };
const release = e => { lift.Pointer(e); if (e.pointerType === 'mouse') { pushed = 0; lift.RightButton(); } };
let pushed = 0; function followButtons(e) { const turned = e.buttons ^ pushed; pushed = e.buttons; for (const [name, bit] of [['Pointer', 1], ['RightButton', 2]]) if (turned & bit) (e.buttons & bit ? press : lift)[name](e); }
canvas.addEventListener('pointerleave', () => { mouseOver = false; });
canvas.addEventListener('pointermove', e => { if (leading === null || leading === e.pointerId) { aim(e); mouseOver = e.pointerType === 'mouse'; } drag(e); if (e.pointerType === 'mouse' && canvas.hasPointerCapture(e.pointerId)) followButtons(e); });
canvas.addEventListener('pointerdown', e => {
  mouseOver = e.pointerType === 'mouse';
  aim(e); canvas.setPointerCapture(e.pointerId); speaker.wakeOnUserGesture(); canvas.focus();
  if (e.pointerType === 'mouse') { pushed = 0; followButtons(e); } else press.Pointer(e); });
addEventListener('click', e => { const byPointer = e.detail > 0; if (byPointer && e.target.closest('button, a, input[type=color]')) canvas.focus({ preventScroll: true }); });
canvas.addEventListener('contextmenu', e => e.preventDefault());
addEventListener('pointerup', e => { drag(e); release(e); }); addEventListener('pointercancel', release);
function read() {
  const signals = new Set([...down, ...[...grips.values()].flatMap(g => g.signals), ...tapped]), place = touchDown ?? pointer, pressed = byMouse ? ['Pointer', 'LeftButton'] : ['Pointer']; if (touchDown) for (const s of pressed) signals.add(s);
  const liftFirst = touchDown && touchedBefore; if (liftFirst) for (const s of pressed) signals.delete(s); else touchDown = null;
  if (mouseOver) signals.add('MouseOver');
  const pressedAgain = [...again].filter(s => lastRead.has(s)); for (const s of pressedAgain) signals.delete(s);
  touchedBefore = signals.has('Pointer'); lastRead = signals; lifted.clear(); again.clear(); tapped.clear(); for (const s of pressedAgain) tapped.add(s); return { held: held(session.actions, signals), ...place };
}
const nextInput = () => { if (session.live) return read(); forgetTaps(); return null; };

let galleryWears = 0;
const arrivalWaiters = [];
const arrived = () => arrivalWaiters.splice(0).forEach(f => f());
const paint = () => { const t = performance.now(); screen.draw(session.draw()); info.draw = performance.now() - t; const worn = screen.worn; wardrobe.follow(); if (worn !== galleryWears) { galleryWears = worn; setTimeout(showGallery); } };
function guard(f) {
  try { return f(); } catch (e) {
    crashed = true; pause(true); session.recover(); report([{ text: `計算が止まりました。最後の控えに戻して止めています。\n${e.message}` }], stopped); $('busy').hidden = true; arrived(); return false;
  }
}
const heardNow = () => !paused && !document.hidden;
addEventListener('visibilitychange', () => speaker.letMusicPlay(heardNow()));
function pause(on) { paused = on; speaker.letMusicPlay(heardNow()); if (!on) forgetTaps(); $('toggle').textContent = on ? '▶' : '⏸'; $('toggle').title = on ? '動かす(P)' : '止める(P)'; }
let before = performance.now(), debt = 0, average = 0;
function frame(now) {
  requestAnimationFrame(frame); if (!session?.state) return;
  if (session.goal !== undefined) return void chase();
  debt = Math.min(debt + now - before, STEP * 4); before = now;
  if (paused) { debt = 0; return; }
  let stepped = false;
  while (debt >= STEP - 0.5) {
    debt -= STEP;
    if (loop && session.tick >= loop.to) { session.seek(loop.from); }
    const t = performance.now();
    if (guard(() => { advance(); return true; }) === false) break;
    average = average * 0.95 + (performance.now() - t) * 0.05; stepped = true;
    if (session.game.cueCount()) speaker.play(session.sounds());
  }
  if (stepped) { guard(() => { paint(); speaker.follow(session.music()); }); status(); }
}
function chase() {
  forgetTaps();
  const done = guard(() => session.seek(session.goal, 24)); if (crashed) return;
  $('busy').hidden = done; $('busy').textContent = `記録を再生しています ${(session.tick / 60).toFixed(0)} / ${((session.goal ?? session.tick) / 60).toFixed(0)}秒`;
  if (done) { before = performance.now(); guard(paint); status(); arrived(); }
}
const go = tick => new Promise(ok => { forgetTaps(); const done = guard(() => session.seek(tick, 24)); if (done) { guard(paint); status(); ok(); } else if (session.goal === undefined) ok(); else arrivalWaiters.push(ok); });

let slow = 0;
function status() {
  $('seek').max = session.log.length; $('seek').value = session.tick; $('clock').textContent = `${(session.tick / 60).toFixed(1)} / ${(session.log.length / 60).toFixed(1)}秒`;
  $('cut').hidden = session.live; if (slow++ % 15) return;
  $('stats').textContent = `計算 ${average.toFixed(2)}ミリ秒　描画 ${info.draw?.toFixed(2)}ミリ秒\n図形 ${screen.shapes}` + (info.reload ? `\n反映 ${info.reload}` : '');
}

$('toggle').onclick = () => { crashed = false; pause(!paused); };
$('prev').onclick = () => { pause(true); go(session.tick - 1); };
$('next').onclick = () => { pause(true); guard(() => { advance(); paint(); }); status(); };
$('seek').oninput = e => { pause(true); go(+e.target.value); };
$('back').onclick = () => { go(session.tick - 180); pause(false); };
$('cut').onclick = () => { setLoop(null); session.cut(); pause(false); status(); canvas.focus(); };
function setLoop(l) { loop = l; $('loop').setAttribute('aria-pressed', !!l); }
$('loop').onclick = () => { if (loop) return setLoop(null); const to = session.tick; if (to < 30) return; setLoop({ from: Math.max(0, to - 180), to }); pause(false); };
$('fresh').onclick = () => { setLoop(null); shelf.startFrom(Date.now()); pause(false); paint(); status(); canvas.focus(); };
$('volume').oninput = e => speaker.setVolume(+e.target.value);

function apply() { const ok = session.tune(tuningValues(knobs, changed)); if (paused && ok) guard(paint); return ok; }
function showKnobs() {
  $('knobs').replaceChildren(...knobs.map(k => {
    const l = document.createElement('label');
    const o = document.createElement('output'), i = document.createElement('input'), whole = [k.lo, k.hi, k.default].every(Number.isInteger) && k.hi > 5;
    l.className = 'knob'; i.type = 'range'; i.min = k.lo; i.max = k.hi; i.step = whole ? 1 : (k.hi - k.lo) / 200; i.value = o.textContent = changed[k.name] ?? k.default;
    i.oninput = () => { changed[k.name] = +i.value; o.textContent = whole ? i.value : (+i.value).toFixed(2); apply(); };
    l.append(k.label, o, i); return l;
  }));
}
const showActions = () => $('actions').replaceChildren(...session.actions.filter(a => !/\.(right|up|down)$/.test(a.name)).flatMap(a => [['dt', a.label], ['dd', a.sources.map(spokenInput).join('、')]].map(([tag, words]) => { const e = document.createElement(tag); e.textContent = words; return e; })));
const post = (url, body) => fetch(url, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
const wardrobe = new Wardrobe({
  box: $('palette'), screen, repaint: () => { if (session?.state) guard(paint); showGallery(); },
  async send(url, body) { const r = await (await post(url, body)).json(); report(r.error ? [{ text: r.error }] : [], unsaved); return !r.error; },
});
$('store').onclick = () => post('/tuning', changed);
$('defaults').onclick = () => { changed = {}; apply(); showKnobs(); };

$('keep').onclick = async () => { const r = await (await post('/replay', session.save())).json(); $('keep').textContent = '保存しました'; $('keep').title = r.file; setTimeout(() => $('keep').textContent = '記録を保存', 1500); };
$('open').onclick = () => $('file').click();
$('file').onchange = async e => { const f = e.target.files[0]; e.target.value = ''; if (f) try { open(JSON.parse(await f.text())); if (trouble.game.title === unopened) report([]); } catch (e) { report([{ text: String(e.message ?? e) }], unopened); } };
const hand = (blob, name) => { const a = Object.assign(document.createElement('a'), { href: URL.createObjectURL(blob), download: name }); a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 60000); };
function picture() {
  const shapes = session.draw(), { width, height } = canvas; screen.resize(SIZE.width, SIZE.height); screen.draw(shapes);
  const taken = new Promise((ok, no) => canvas.toBlob(b => b ? ok(b) : no(new Error('画像にできませんでした')))); screen.resize(width, height); screen.draw(shapes); return taken;
}
const picturing = use => async () => { if (session?.state && session.goal === undefined) try { const taken = await guard(picture); if (!taken) return; await use(taken); if (trouble.game.title === unpictured) report([]); } catch (e) { report([{ text: String(e.message ?? e) }], unpictured); } };
$('picture').onclick = picturing(b => hand(b, `${game}-${session.tick}.png`));
$('thumbnail').onclick = picturing(async b => {
  const r = await fetch(`/thumbnail?game=${game}`, { method: 'POST', headers: { 'content-type': b.type }, body: b }); if (!r.ok) throw new Error(await r.text());
  $('thumbnail').textContent = '保存しました'; $('thumbnail').title = (await r.json()).file; setTimeout(() => $('thumbnail').textContent = '一覧の画像にする', 1500);
});
let filming = null; const filmOf = (from, to, more) => film({ played: session, from, to, themes: screen.themes, tried: screen.tried, album: screen.album, boxes: screen.boxes, ...more });
$('film').onclick = async () => {
  if (filming) return filming.abort();
  if (session.goal !== undefined) return; const to = session.tick, seconds = +$('span').value, from = seconds ? Math.max(0, to - seconds * 60) : 0; if (from === to) return;
  const { signal } = filming = new AbortController(), show = part => { $('film').textContent = `やめる ${Math.floor(part * 100)}%`; }; pause(true); $('span').disabled = true; show(0);
  try { hand(await filmOf(from, to, { signal, onProgress: show }), `${game}-${Math.floor(from / 60)}-${Math.ceil(to / 60)}.mp4`); if (trouble.game.title === unfilmed) report([]); } catch (e) { if (!signal.aborted) report([{ text: String(e.message ?? e) }], unfilmed); }
  filming = null; $('span').disabled = false; $('film').textContent = '動画を保存';
};
$('span').onchange = () => canvas.focus();
const stopped = '実行中のエラー';
const unpictured = '画像を保存できませんでした';
const unfilmed = '動画を作れませんでした';
const unsaved = '配色を保存できませんでした';
const undropped = '絵を変えられませんでした';
const unopened = '記録を開けませんでした';
function open(data) { session.open(data); shelf.ignore(); setLoop(null); changed = Object.fromEntries(knobs.map((k, i) => [k.name, session.values[i]])); showKnobs(); pause(false); paint(); status(); }
let game; const recordOfThisGame = () => `igata ${game}`;
const stash = () => { try { sessionStorage[recordOfThisGame()] = JSON.stringify({ ...session.save(), saved: session.saved, shelf: shelf.standing }); } catch { } };
const shelf = {
  standing: { keeping: false, stopped: null, inWorld: null, inStorage: null }, unwritten: new Map(),
  placeFor(saved) { const [shape] = saved.split(' '); return `igata ${game} saved ${shape}`; },
  read() { const now = session.toSave(); if (now === null) return null; const place = this.placeFor(now); try { return this.unwritten.get(place) ?? localStorage.getItem(place); } catch { return null; } },
  stand(standing) { this.standing = standing; reportShelf(standing.stopped); },
  setAside(unreadable) { try { localStorage.setItem(`igata ${game} unread ${unreadable}`, unreadable); return true; } catch { return false; } },
  startFrom(seed) {
    const inStorage = this.read(), safe = session.reads(inStorage) || this.setAside(inStorage);
    session.fresh(seed, inStorage); this.stand({ keeping: safe, stopped: safe ? null : 'noRoom', inWorld: session.toSave(), inStorage });
  },
  ignore() { this.stand({ ...this.standing, keeping: false, stopped: null }); },
  replace(before) {
    const now = session.toSave(), { keeping, inWorld, inStorage } = this.standing; if (!keeping || now === before) return;
    if (before !== inWorld || this.read() !== inStorage) return this.stand({ ...this.standing, keeping: false, stopped: 'apart' });
    this.standing = { ...this.standing, inWorld: now, inStorage: now }; const place = this.placeFor(now);
    try { localStorage.setItem(place, now); this.unwritten.delete(place); } catch { this.unwritten.set(place, now); }
  },
};
function advance() { const input = nextInput(), before = input && session.toSave(); session.step(input); if (input) shelf.replace(before); }

const trouble = { game: { notes: [] }, tuning: { notes: [] }, shelf: { notes: [] }, pictures: { notes: [] }, drop: { notes: [] }, gallery: { notes: [] } };
function report(notes, title = '直前のコードのまま動いています') {
  trouble.game = { title, notes }; showTrouble();
}
function reportTuning(problem) { trouble.tuning = { title: 'tuning.json を直すまで、前の値か初期値で動きます', notes: problem ? [{ text: problem }] : [] }; showTrouble(); }
const whyStopped = {
  apart: '残してある記録と、いまの世界の記録が食い違っています。「最初から」で、残してある記録から始めます。',
  noRoom: '残してある記録を読めず、控えを取る空きもありません。ブラウザの保存の空きを増やして、「最初から」を押します。',
};
function reportShelf(stopped) { trouble.shelf = { title: '記録を残すのを止めています', notes: stopped ? [{ text: whyStopped[stopped] }] : [] }; showTrouble(); }
function showTrouble() {
  const all = Object.values(trouble).filter(t => t.notes.length); $('errors').hidden = !all.length;
  const heading = title => { const h = document.createElement('h3'); h.textContent = title; return h; };
  $('errors').replaceChildren(...all.flatMap(({ title, notes }) => [heading(title), ...notes.map(n => { const p = document.createElement('pre'); if (n.file) { const b = document.createElement('b'); b.textContent = `${n.file}:${n.line}:${n.column}\n`; p.append(b); } p.append(n.text); return p; })]));
}

const painted = () => new Promise(ok => requestAnimationFrame(() => { const c = new MessageChannel(); c.port1.onmessage = ok; c.port2.postMessage(0); }));
const bytes = async url => { const r = await fetch(url); if (!r.ok) throw new Error(`${url} を読めません`); return r.arrayBuffer(); };
const dropOutOfRange = () => { for (const k of knobs) if (!withinRange(k, changed[k.name])) delete changed[k.name]; };
const album = new Album(bytes); let hung;
async function readyToHang({ pictures, pictureProblem }) {
  const news = JSON.stringify([pictures, pictureProblem]); if (news === hung) return () => { };
  const { album: gathered, broken } = await album.gather(pictures);
  return () => { hung = broken.length ? undefined : news; screen.album = gathered; tellPictures(pictures, [pictureProblem, ...broken].filter(Boolean).join('\n')); };
}
const hang = async m => { const show = await readyToHang(m); show(); if (session.state) guard(paint); setTimeout(showGallery); };
function tellPictures(pictures, problem) {
  trouble.pictures = { title: '画像を直すまで、使える絵だけで動きます', notes: problem ? [{ text: problem }] : [] }; showTrouble(); listed = pictures;
}
function reportDrop(problem) { trouble.drop = { title: undropped, notes: problem ? [{ text: problem }] : [] }; showTrouble(); }
const gallery = new Gallery({
  box: $('drawn'), save: hand, report: reportDrop,
  async change(url, name, body) { const r = await (await fetch(`${url}?${new URLSearchParams({ game, name })}`, { method: 'POST', body })).json(); if (r.error) throw new Error(r.error); },
});
let listed = [], samples = [];
function measurePictures() { samples = samplesOf(session.pictures()).map(shapes => ({ shapes, box: boxOf(shapes) })); screen.boxes = samples.map(s => s.box); }
function showGallery() {
  if (window.IGATA || query.has('shot') || !session?.state) return;
  const notes = []; try { gallery.show(listed, samples, screen.themes[screen.tried ?? screen.worn] ?? []); } catch (e) { notes.push({ text: String(e.message ?? e) }); }
  trouble.gallery = { title: '絵の一覧を出せませんでした', notes }; showTrouble();
}
let shown, edition, heard;
const tuningText = m => JSON.stringify([m.tuning, m.tuningProblem]);
function adoptTuning(m) {
  heard = tuningText(m); reportTuning(m.tuningProblem);
  if (session.values && !m.tuningProblem) { changed = { ...m.tuning }; apply(); showKnobs(); guard(paint); }
}
async function update(m) {
  const tuningSolved = trouble.tuning.notes.length > 0 && !m.tuningProblem;
  knobs = m.knobs; if (!session.values || tuningSolved) changed = { ...m.tuning }; dropOutOfRange();
  const at = session.log.length ? session.tick : 0, isFirst = !session.state;
  const interrupted = m.edition !== edition && filming; if (interrupted) interrupted.abort();
  const showNewPictures = await readyToHang(m); if (m.edition !== edition) reportDrop(null);
  const kept = await session.load(m.code, bytes, m.fingerprint, tuningValues(knobs, changed)); showNewPictures(); measurePictures();
  crashed = false; if (m.edition !== edition || ![stopped, unfilmed].includes(trouble.game.title)) report([]); if (interrupted) report([{ text: '途中で、コードが変わりました' }], unfilmed); reportTuning(m.tuningProblem); wardrobe.adopt(m.palette); showKnobs(); showActions();
  if (isFirst) shelf.startFrom(session.seed);
  if (kept) guard(() => speaker.follow(session.music(), { rewritten: true }));
  if (!kept && at) await go(at);
  else if (loop && !m.quiet) session.seek(loop.from);
  shown = m.id; edition = m.edition; guard(paint); await painted(); setTimeout(showGallery);
  if (m.sound && session.game.cueCount()) speaker.play(session.sounds());
  return kept;
}
let queue = Promise.resolve();
const inOrder = f => queue = queue.then(f).catch(e => report([{ text: String(e.message ?? e) }], '読み込めませんでした'));

async function start() {
  const alone = window.IGATA, first = alone ?? await (await fetch('/state')).json(); game = first.game;
  document.body.classList.toggle('alone', !!alone); if (alone) $('model').removeAttribute('target');
  session = new Session(await Runtime.load(await bytes(first.runtime ?? '/runtime.wasm')), +(query.get('seed') ?? 1));
  $('busy').hidden = true;
  window.igata = { session, go, pause, screen, get info() { return { ...info, step: average }; } };
  if (first.code) await update(first); if (first.notes?.length) report(first.notes); reportTuning(first.tuningProblem); heard = tuningText(first);
  if (query.has('shot')) {
    const [unhung] = trouble.pictures.notes; if (unhung) throw new Error(unhung.text);
    const data = await (await fetch('/shot-input')).json(); pause(true); session.open(data.replay); const shot = b => fetch('/shot', { method: 'POST', headers: { 'content-type': b.type }, body: b });
    if (data.film) { session.seek(data.film.to); return void await shot(await filmOf(data.film.from, data.film.to)); }
    session.seek(data.tick); paint(); canvas.toBlob(shot); return;
  }
  fit(); requestAnimationFrame(frame);
  if (!alone) {
    const left = sessionStorage[recordOfThisGame()]; if (left) { const d = JSON.parse(left); if (d.ticks && d.actions) { session.open({ ...d, saved: session.reads(d.saved ?? null) ? d.saved : null, tuning: null }); session.saved = d.saved ?? null; if (d.shelf) shelf.stand(d.shelf); await go(d.ticks); } }
    setInterval(stash, 2000); addEventListener('pagehide', stash);
    const es = new EventSource('/events');
    es.onmessage = e => { const m = JSON.parse(e.data); if (m.game && m.game !== game) return location.reload(); inOrder(async () => {
      if (m.kind === 'errors') return report(m.notes);
      if (m.kind === 'pictures') { reportDrop(null); await hang(m); await painted(); return post('/painted', { id: m.id, kept: true }); }
      if (m.kind === 'tuning') {
        adoptTuning(m); await painted(); return post('/painted', { id: m.id, kept: true });
      }
      const news = m.code && m.id !== shown, kept = news && await update(m); if (!news && m.pictures) await hang(m); if (tuningText(m) !== heard) adoptTuning(m); if (m.quiet) return m.notes.length ? report(m.notes) : undefined;
      const r = await (await post('/painted', { id: m.id, kept })).json(); info.reload = `${(r.total / 1000).toFixed(2)}秒${kept ? '' : '(最初から再生)'}`;
    }); };
  }
}
start().catch(e => { if (query.has('shot')) post('/shot-failed', { text: String(e.message ?? e) }); report([{ text: String(e.stack ?? e) }], '始められませんでした'); });
