import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';

const names = { left: 'ArrowLeft', right: 'ArrowRight', up: 'ArrowUp', down: 'ArrowDown', enter: 'Enter', space: 'Space', escape: 'Escape', backspace: 'Backspace', tab: 'Tab', shift: 'ShiftLeft' };
const numbers = { ArrowLeft: 37, ArrowUp: 38, ArrowRight: 39, ArrowDown: 40, Enter: 13, Space: 32, Escape: 27, Backspace: 8, Tab: 9, ShiftLeft: 16, Comma: 188, Period: 190 };
const texts = { Enter: '\r', Space: ' ', Comma: ',', Period: '.' };
function keyOf(word) {
  const code = names[word.toLowerCase()] ?? (/^[a-z]$/i.test(word) ? 'Key' + word.toUpperCase() : /^\d$/.test(word) ? 'Digit' + word : word);
  const letter = code.match(/^(?:Key|Digit)(.)$/)?.[1], text = texts[code] ?? letter?.toLowerCase();
  if (!letter && !numbers[code]) throw new Error(`キー ${word} を知りません。left、right、up、down、enter、space、escape、backspace、tab、shift、英字、数字で書きます。`);
  return { code, key: code === 'Enter' ? 'Enter' : text ?? code, text, windowsVirtualKeyCode: numbers[code] ?? letter.charCodeAt(0) };
}

function holdClock() {
  let now = 0, id = 0; const queue = new Map(), channel = new MessageChannel(), waits = [];
  channel.port1.onmessage = () => waits.shift()();
  const rest = () => new Promise(ok => { waits.push(ok); channel.port2.postMessage(0); });
  performance.now = () => now; Date.now = () => now;
  window.requestAnimationFrame = f => { queue.set(++id, f); return id; }; window.cancelAnimationFrame = i => queue.delete(i);
  const tick = ms => { now += ms; const fs = [...queue.values()]; queue.clear(); for (const f of fs) try { f(now); } catch (e) { reportError(e); } return queue.size > 0; };
  const shown = e => e.getClientRects().length > 0;
  const find = what => {
    if (!what) throw new Error('相手を書きます');
    try { const e = document.querySelector(what); if (e) return e; } catch { }
    const all = [...document.querySelectorAll('button, a, label')].filter(shown), text = e => e.textContent.trim();
    const e = all.find(e => text(e) === what) ?? all.find(e => text(e).startsWith(what)); if (!e) throw new Error(`画面に「${what}」がありません`); return e;
  };
  window.igataPage = {
    async wait(n) { for (let i = 0; i < n; i++) { tick(1000 / 60); await rest(); } },
    async settle(ms) { for (let t = 0; t < ms; t += 10) { tick(0); await new Promise(ok => setTimeout(ok, 10)); } },
    async ready() {
      while (document.readyState === 'loading') await new Promise(ok => setTimeout(ok, 10));
      const errors = document.getElementById('errors'), game = document.getElementById('canvas');
      for (let t = 0; t < (game ? 2000 : 5000); t++) { const looping = tick(0); if (game ? looping || errors?.hidden === false : document.querySelector('[data-shown]')) return; await new Promise(ok => setTimeout(ok, 10)); }
      throw new Error(game ? 'ゲームが始まりません' : '図が出ません');
    },
    where(what) {
      const e = find(what); if (!shown(e)) throw new Error(`「${what}」は隠れています`);
      e.scrollIntoView({ block: 'nearest' }); const r = e.getBoundingClientRect(), at = { x: r.x + r.width / 2, y: r.y + r.height / 2 }, top = document.elementFromPoint(at.x, at.y);
      if (!e.contains(top)) throw new Error(`「${what}」は、ほかの物に覆われています`); return at;
    },
    set(what, value) {
      const e = find(what), input = e.matches('input') ? e : e.querySelector('input'); if (!input) throw new Error(`「${what}」に値を入れる所がありません`);
      if (input.type === 'range' && !(+value >= +input.min && +value <= +input.max)) throw new Error(`「${what}」に入るのは ${input.min} から ${input.max} です`);
      input.value = value; if (input.type !== 'range' && input.value !== value) throw new Error(`「${what}」に ${value} は入りません`);
      input.dispatchEvent(new Event('input', { bubbles: true }));
    },
    state() { const e = document.getElementById('errors'); return { tick: window.igata?.session.tick, errors: e && !e.hidden ? e.innerText : '' }; },
  };
}

class Tab {
  #socket; #serial = 0; #waits = new Map(); heard = []; opened = null;
  static async open(port) {
    const pages = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json(), tab = new Tab();
    tab.#socket = new WebSocket(pages.find(p => p.type === 'page').webSocketDebuggerUrl);
    await new Promise((ok, no) => { tab.#socket.onopen = ok; tab.#socket.onerror = () => no(new Error('ブラウザとつながりません')); });
    tab.#socket.onmessage = e => tab.#receive(JSON.parse(e.data));
    tab.#socket.onclose = () => { for (const w of tab.#waits.values()) w.no(new Error('ブラウザが閉じました')); };
    return tab;
  }
  #receive({ id, result, error, method, params }) {
    if (id) { const w = this.#waits.get(id); this.#waits.delete(id); return error ? w.no(new Error(error.message)) : w.ok(result); }
    if (method === 'Runtime.exceptionThrown') { const d = params.exceptionDetails; this.heard.push({ bad: true, text: d.exception?.description ?? d.text }); }
    if (method === 'Page.windowOpen') this.opened = params.url;
    if (method === 'Runtime.consoleAPICalled') this.heard.push({ bad: ['error', 'assert'].includes(params.type), text: `${params.type}: ${params.args.map(a => a.value ?? a.description ?? a.type).join(' ')}` });
    const causedByShot = text => text.includes('GL Driver Message');
    if (method === 'Log.entryAdded' && !causedByShot(params.entry.text)) this.heard.push({ bad: params.entry.level === 'error', text: `${params.entry.level}: ${params.entry.text} ${params.entry.url ?? ''}` });
  }
  send(method, params = {}) {
    const id = ++this.#serial;
    return new Promise((ok, no) => {
      const timer = setTimeout(() => { this.#waits.delete(id); no(new Error(`60秒待っても、画面が応えません(${method})`)); }, 60000), end = f => v => { clearTimeout(timer); f(v); };
      this.#waits.set(id, { ok: end(ok), no: end(no) }); this.#socket.send(JSON.stringify({ id, method, params }));
    });
  }
  async call(name, ...args) {
    const r = await this.send('Runtime.evaluate', { expression: `igataPage.${name}(${args.map(a => JSON.stringify(a)).join()})`, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails) throw new Error((r.exceptionDetails.exception?.description ?? r.exceptionDetails.text).split('\n')[0].replace(/^Error: /, '')); return r.result.value;
  }
}

function launch(exe, dir) {
  const child = spawn(exe, ['--headless=new', '--no-first-run', '--disable-background-networking', '--disable-component-update', '--enable-unsafe-swiftshader', '--mute-audio', ...(process.getuid?.() === 0 ? ['--no-sandbox'] : []), '--remote-debugging-port=0', `--user-data-dir=${dir}`, 'about:blank'], { stdio: 'ignore' });
  child.gone = new Promise(ok => { child.on('error', ok); child.on('exit', c => ok(new Error(`ブラウザが終わりました(${c})`))); }); child.gone.then(e => child.dead = e); return child;
}
async function portOf(child, dir) {
  for (let i = 0; i < 300; i++) {
    if (child.dead) throw child.dead;
    try { const port = parseInt(fs.readFileSync(path.join(dir, 'DevToolsActivePort'), 'utf8')); if (port) return port; } catch { }
    await new Promise(ok => setTimeout(ok, 50));
  }
  throw new Error('ブラウザが15秒で始まりませんでした');
}
async function removeOnceUnused(dir) {
  for (let i = 0; ; i++) try { return fs.rmSync(dir, { recursive: true, force: true }); } catch (e) { if (i === 30) return console.error(`${dir} を消せませんでした(${e.code})`); await new Promise(ok => setTimeout(ok, 100)); }
}

export const verbs = `  wait N            Nステップ進める(60で1秒)
  tap キー           1回押す。left right up down enter space escape backspace tab shift、英字、数字
  hold キー+キー N   押したままNステップ進める
  click 相手         ボタンの文字、CSSの指定、「横,縦」のどれかを押す
  rightclick 横,縦  右ボタンで押す
  move 横,縦        押さずにマウスを動かす
  drag 横,縦 横,縦   押したまま動かして離す
  set 相手 値        調整値などを入力する
  load 記録.json     記録を開く。続けて set #seek N で、その時点へ飛ぶ
  open 場所          ほかの画面を開く。/model.html はモデルの図、/model.html?since=main は変更前との差分
  shot [名前]        現在の画面を撮影する。--size より長いページは全体が入る
  film 枚数 間隔     指定した間隔(ステップ数)で続けて撮影する`;

export async function drive({ exe, url, script, out, size: [width, height], log = console.log }) {
  const steps = script.split(/[;\n]/).map(s => s.trim()).filter(Boolean);
  let child, tab, count = 0;
  const key = (type, word) => { const { text, ...k } = keyOf(word); return tab.send('Input.dispatchKeyEvent', { type, ...k, ...(type === 'keyDown' && text ? { text } : {}) }); };
  const visit = async where => { const r = await tab.send('Page.navigate', { url: new URL(where, url).href }); if (r.errorText) throw new Error(`${where} を開けません(${r.errorText})`); await loaded(); };
  const leavingOldPage = e => /navigated|context|igataPage/.test(e.message);
  const loaded = async () => { for (; ;) try { await tab.call('ready'); return await tab.call('settle', 100); } catch (e) { if (!leavingOldPage(e)) throw e; await new Promise(ok => setTimeout(ok, 20)); } };
  const stepsWithinTimeout = 300, advance = async n => { for (; n > 0; n -= stepsWithinTimeout) await tab.call('wait', Math.min(n, stepsWithinTimeout)); };
  let shown = ''; const noteShownErrors = async () => { const { errors } = await tab.call('state'); if (errors && errors !== shown) tab.heard.push({ bad: true, text: `画面のエラー表示: ${errors}` }); shown = errors; };
  const natural = (word, what) => { if (!/^\d+$/.test(word ?? '')) throw new Error(`${what}を、0以上の整数で書きます`); return +word; };
  const shot = async name => {
    const file = path.join(out, `${name ?? String(++count).padStart(2, '0')}.png`), { cssContentSize: c } = await tab.send('Page.getLayoutMetrics');
    const { data } = await tab.send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: c.height > height || c.width > width, clip: { x: 0, y: 0, width: Math.max(width, c.width), height: Math.max(height, c.height), scale: 1 } });
    fs.writeFileSync(file, Buffer.from(data, 'base64')); const { tick } = await tab.call('state'); log(file + (tick === undefined ? '' : `  ステップ ${tick}`));
  };
  const mouse = (type, at, button = 'left') => tab.send('Input.dispatchMouseEvent', { type, ...at, button: type === 'mouseMoved' ? 'none' : button, buttons: type === 'mouseReleased' ? 0 : button === 'left' ? 1 : 2, clickCount: 1 });
  const spotOf = word => { const spot = word?.match(/^(\d+),(\d+)$/); if (!spot) throw new Error('場所を「横,縦」で書きます'); return { x: +spot[1], y: +spot[2] }; };
  const acts = {
    wait: n => advance(natural(n, 'ステップ数')),
    async tap(k) { await key('keyDown', k); await key('keyUp', k); await tab.call('wait', 1); },
    async hold(ks, n) { const all = (ks ?? '').split('+'), many = natural(n, 'ステップ数'); for (const k of all) await key('keyDown', k); await advance(many); for (const k of all) await key('keyUp', k); },
    async click(...words) {
      const what = words.join(' '), spot = what.match(/^(\d+),(\d+)$/), at = spot ? { x: +spot[1], y: +spot[2] } : await tab.call('where', what);
      await tab.send('Input.dispatchMouseEvent', { type: 'mouseMoved', ...at, button: 'none' }); for (const type of ['mousePressed', 'mouseReleased']) await mouse(type, at);
      await tab.call('settle', 100);
      if (tab.opened) throw new Error(`別のタブで開きました。代わりに open ${new URL(tab.opened).pathname} と書きます`);
    },
    async move(place) { await mouse('mouseMoved', spotOf(place)); await tab.call('wait', 1); },
    async rightclick(place) { for (const type of ['mousePressed', 'mouseReleased']) await mouse(type, spotOf(place), 'right'); await tab.call('wait', 1); },
    async drag(start, goal) {
      const [a, b] = [start, goal].map(spotOf);
      for (const [type, at] of [['mousePressed', a], ['mouseMoved', b], ['mouseReleased', b]]) { await mouse(type, at); await tab.call('wait', 1); }
    },
    async set(...words) { const value = words.pop(); await tab.call('set', words.join(' '), value); await tab.call('settle', 50); },
    async load(...words) {
      const file = path.resolve(words.join(' ')); if (!fs.existsSync(file)) throw new Error(`${file} がありません`);
      const { root } = await tab.send('DOM.getDocument'), { nodeId } = await tab.send('DOM.querySelector', { nodeId: root.nodeId, selector: '#file' });
      await tab.send('DOM.setFileInputFiles', { nodeId, files: [file] }); await tab.call('settle', 100);
    },
    open: where => visit(where),
    shot,
    async film(n, every) { const many = natural(n, '枚数'), gap = natural(every, '間隔'); for (let i = 0; i < many; i++) { if (i) await advance(gap); await shot(); } },
  };
  for (const s of steps) if (!Object.hasOwn(acts, s.split(/\s+/)[0])) throw new Error(`「${s}」が分かりません。書けるのは次の物です。\n${verbs}`);
  fs.mkdirSync(out, { recursive: true }); const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'igata-'));
  const quit = async () => { child?.kill('SIGKILL'); await child?.gone; await removeOnceUnused(dir); process.exit(130); };
  for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, quit);
  try {
    child = launch(exe, dir); tab = await Tab.open(await portOf(child, dir));
    for (const area of ['Page', 'Runtime', 'Log', 'DOM']) await tab.send(area + '.enable');
    await tab.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
    await tab.send('Page.addScriptToEvaluateOnNewDocument', { source: `(${holdClock})()` });
    await visit('/'); await noteShownErrors();
    for (const s of steps) {
      const [verb, ...words] = s.split(/\s+/);
      try { await acts[verb](...words); await noteShownErrors(); } catch (e) { e.message = `「${s}」で止まりました: ${e.message}`; await noteShownErrors().catch(() => { }); await shot('failed').catch(() => { }); throw e; }
    }
  } finally {
    for (const { text } of tab?.heard ?? []) log(text);
    await Promise.race([tab?.send('Browser.close').catch(() => { }), new Promise(ok => setTimeout(ok, 2000))]); child?.kill(); await child?.gone;
    await removeOnceUnused(dir); for (const signal of ['SIGINT', 'SIGTERM']) process.off(signal, quit);
  }
  return !tab.heard.some(h => h.bad);
}
