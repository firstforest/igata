// 音の部品の列を、その場で波形にして鳴らす。
const shapes = ['sine', 'square', 'sawtooth', 'triangle'];
export class Speaker {
  volume = 0.7;
  /** ブラウザの決まりで、最初の操作の後でないと音を出せない。 */
  wake() {
    if (this.ac) return void this.ac.resume();
    const ac = this.ac = new AudioContext(); this.out = ac.createGain(); this.out.gain.value = this.volume;
    const limit = ac.createDynamicsCompressor(); this.out.connect(limit).connect(ac.destination);
    const n = this.noise = ac.createBuffer(1, ac.sampleRate, ac.sampleRate), d = n.getChannelData(0); let s = 1;
    for (let i = 0; i < d.length; i++) { s = (Math.imul(s, 1664525) + 1013904223) | 0; d[i] = s / 2147483648; }
  }
  setVolume(v) { this.volume = v; if (this.out) this.out.gain.value = v; }
  play(b) {
    if (!this.ac || this.ac.state !== 'running') return; const { ac } = this; let i = 0;
    const curve = () => { const n = b[i++], c = []; for (let k = 0; k < n; k++) c.push([b[i++], b[i++]]); return c; };
    const follow = (param, c, t, least) => c.forEach(([at, v], k) => k ? param.linearRampToValueAtTime(Math.max(least, v), t + at) : param.setValueAtTime(Math.max(least, v), t + at));
    while (i < b.length) {
      const wave = b[i++], t = ac.currentTime + 0.002 + b[i++], pitch = curve(), loud = curve(), gain = ac.createGain(); let from;
      if (wave === 4) { from = ac.createBufferSource(); from.buffer = this.noise; from.loop = true; const f = ac.createBiquadFilter(); follow(f.frequency, pitch, t, 10); from.connect(f).connect(gain); }
      else { from = ac.createOscillator(); from.type = shapes[wave]; follow(from.frequency, pitch, t, 1); from.connect(gain); }
      follow(gain.gain, loud, t, 0); gain.connect(this.out); from.start(t); from.stop(t + (loud.at(-1)?.[0] ?? 0) + 0.02);
    }
  }
}
