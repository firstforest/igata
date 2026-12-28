const shapes = ['sine', 'square', 'sawtooth', 'triangle'], NOISE = 4;

function readVoices(b) {
  const voices = []; let i = 0;
  const curve = () => { const n = b[i++], c = []; for (let k = 0; k < n; k++) c.push([b[i++], b[i++]]); return c; };
  while (i < b.length) voices.push({ wave: b[i++], delay: b[i++], pitch: curve(), loud: curve() });
  return voices;
}

class Output {
  constructor(ac) {
    this.ac = ac; this.out = ac.createGain(); this.out.connect(ac.createDynamicsCompressor()).connect(ac.destination);
    const n = this.noise = ac.createBuffer(1, ac.sampleRate, ac.sampleRate), d = n.getChannelData(0); let s = 1;
    for (let i = 0; i < d.length; i++) { s = (Math.imul(s, 1664525) + 1013904223) | 0; d[i] = s / 2147483648; }
  }
  strike({ wave, pitch, loud }, t, out) {
    const { ac } = this, gain = ac.createGain(); let from;
    const follow = (param, c, least) => c.forEach(([at, v], k) => k ? param.linearRampToValueAtTime(Math.max(least, v), t + at) : param.setValueAtTime(Math.max(least, v), t + at));
    if (wave === NOISE) { from = ac.createBufferSource(); from.buffer = this.noise; from.loop = true; const f = ac.createBiquadFilter(); follow(f.frequency, pitch, 10); from.connect(f).connect(gain); }
    else { from = ac.createOscillator(); from.type = shapes[wave]; follow(from.frequency, pitch, 1); from.connect(gain); }
    follow(gain.gain, loud, 0); gain.connect(out); from.start(t); from.stop(t + (loud.at(-1)?.[0] ?? 0) + 0.02);
  }
}

const AHEAD = 0.2, CHANGE = 0.12, SWAP = 0.02;

class Player {
  constructor(output, score, start) {
    const [secondsPerStep, steps, count] = score; this.output = output; this.score = score.slice(); this.secondsPerStep = secondsPerStep; this.length = secondsPerStep * steps; this.start = start;
    this.out = output.ac.createGain(); this.out.connect(output.out); this.layers = []; this.notes = []; let i = 3;
    for (let k = 0; k < count; k++) {
      const size = score[i++], layer = { gain: output.ac.createGain(), level: null }; layer.gain.connect(this.out); this.layers.push(layer);
      for (const voice of readVoices(score.subarray(i, i + size))) this.notes.push({ voice, layer }); i += size;
    }
    this.notes.sort((a, b) => a.voice.delay - b.voice.delay); const { currentTime: now } = output.ac;
    this.lap = Math.max(0, Math.floor((now - start) / this.length)); this.next = this.notes.findIndex(n => this.timeOf(n) >= now); if (this.next < 0) { this.next = 0; this.lap++; }
  }
  timeOf({ voice }) { return this.start + this.lap * this.length + voice.delay; }
  plays(score) { return this.score.length === score.length && this.score.every((v, i) => v === score[i]); }
  setLevels(levels) {
    levels.forEach((level, k) => {
      const layer = this.layers[k], { gain } = layer.gain, { currentTime: now } = this.output.ac; if (layer.level === level) return;
      if (layer.level === null) gain.setValueAtTime(level, now); else gain.setTargetAtTime(level, now, CHANGE); layer.level = level;
    });
  }
  wait(seconds) { this.start += seconds; }
  schedule() {
    const { currentTime: now } = this.output.ac;
    while (this.notes.length && this.timeOf(this.notes[this.next]) < now + AHEAD) {
      const note = this.notes[this.next]; if (note.layer.level > 0) this.output.strike(note.voice, Math.max(now, this.timeOf(note)), note.layer.gain);
      if (++this.next === this.notes.length) { this.next = 0; this.lap++; }
    }
  }
  startIn(secondsPerStep) { const { currentTime: now } = this.output.ac; return now - (now - this.start) % this.length / this.secondsPerStep * secondsPerStep; }
  stop(fade) { const { ac } = this.output, end = ac.createConstantSource(); end.offset.value = 0; end.connect(this.out); this.out.gain.setTargetAtTime(0, ac.currentTime, fade); end.onended = () => this.out.disconnect(); end.start(); end.stop(ac.currentTime + fade * 6); }
}

export class Band {
  #players = []; #heardAt = 0;
  constructor(ac) { this.output = new Output(ac); }
  follow(music, { rewritten = false } = {}) {
    const { ac } = this.output, now = ac.currentTime, gone = now - this.#heardAt - AHEAD, before = [...this.#players]; this.#heardAt = now;
    if (gone > 0) for (const p of before) p.wait(gone);
    const wanted = []; for (let i = 0; i < music.length;) { const size = music[i++], score = music.subarray(i, i += size), levels = [...music.subarray(i, i += score[2])]; wanted.push({ score, levels }); }
    const take = found => found && before.splice(before.indexOf(found), 1)[0];
    const kept = wanted.map(({ score }) => take(before.find(p => p.plays(score))));
    this.#players = wanted.map(({ score, levels }, i) => {
      const old = rewritten && !kept[i] ? before.shift() : undefined, player = kept[i] ?? new Player(this.output, score, old ? old.startIn(score[0]) : now + 0.03);
      old?.stop(SWAP); player.setLevels(levels); player.schedule(); return player;
    });
    for (const p of before) p.stop(CHANGE);
  }
}

export const usualVolume = 0.7;

export class Ensemble {
  constructor(effects, music = effects) { this.effects = new Output(effects); this.band = new Band(music); this.setVolume(usualVolume); }
  setVolume(v) { for (const { out } of [this.effects, this.band.output]) out.gain.value = v; }
  play(b) { const { effects } = this; for (const voice of readVoices(b)) effects.strike(voice, effects.ac.currentTime + 0.002 + voice.delay, effects.out); }
  follow(music, how) { this.band.follow(music, how); }
}

export class Speaker {
  volume = usualVolume; playing = true;
  wakeOnUserGesture() {
    if (!this.ensemble) { this.ensemble = new Ensemble(new AudioContext(), new AudioContext()); this.ensemble.setVolume(this.volume); }
    this.ensemble.effects.ac.resume(); this.#runBand();
  }
  setVolume(v) { this.volume = v; this.ensemble?.setVolume(v); }
  letMusicPlay(playing) { this.playing = playing; this.#runBand(); }
  #runBand() { const ac = this.ensemble?.band.output.ac; if (this.playing) ac?.resume(); else ac?.suspend(); }
  play(b) { if (this.ensemble?.effects.ac.state === 'running') this.ensemble.play(b); }
  follow(music, how) { this.ensemble?.follow(music, how); }
}
