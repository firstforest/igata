import { Runtime, Session } from './core.js';
import { Screen } from './gl.js';
import { Ensemble } from './audio.js';
import { mp4, sampleOf } from './mp4.js';

const FPS = 60, RATE = 48000, SIZE = { width: 1280, height: 720 }, KEY_EVERY = 2 * FPS, WAITING = 8;
const pictureConfig = { codec: 'avc1.640020', ...SIZE, bitrate: 6e6, framerate: FPS, avc: { format: 'avc' } };
const soundConfigs = ['mp4a.40.2', 'opus'].map(codec => ({ codec, sampleRate: RATE, numberOfChannels: 1, bitrate: 128000 }));
const microseconds = frames => Math.round(frames * 1e6 / FPS);

const usable = async (Encoder, configs) => { for (const c of configs) if ((await Encoder.isConfigSupported(c)).supported) return c; };
async function encodings() {
  const picture = globalThis.VideoEncoder && await usable(VideoEncoder, [pictureConfig]), sound = globalThis.AudioEncoder && await usable(AudioEncoder, soundConfigs);
  if (!picture || !sound) throw new Error('このブラウザでは、mp4の動画を作れません。新しいChromeかEdgeで開きます。'); return { picture, sound };
}

class Reel {
  samples = []; #broken = null; #wake = () => { };
  constructor(Encoder, config) {
    this.encoder = new Encoder({ output: (chunk, { decoderConfig } = {}) => { this.config ??= decoderConfig; this.samples.push(sampleOf(chunk)); }, error: e => { this.#broken = e; this.#wake(); } });
    this.encoder.addEventListener('dequeue', () => this.#wake());
    this.encoder.configure(config);
  }
  async add(data, options) {
    try {
      while (!this.#broken && this.encoder.encodeQueueSize >= WAITING) await new Promise(ok => { this.#wake = ok; });
      if (this.#broken) throw this.#broken; this.encoder.encode(data, options);
    } finally { data.close(); }
  }
  async finish() { try { await this.encoder.flush(); } catch (e) { throw this.#broken ?? e; } this.close(); return this; }
  close() { if (this.encoder.state !== 'closed') this.encoder.close(); }
}

const breath = () => new Promise(ok => { const c = new MessageChannel(); c.port1.onmessage = () => { c.port1.close(); ok(); }; c.port2.postMessage(0); });

function perform(session, screen, reel, frames, { signal, onProgress }) {
  const ac = new OfflineAudioContext(1, Math.ceil(frames / FPS * RATE), RATE), ensemble = new Ensemble(ac);
  return new Promise((ok, no) => {
    const at = frame => ac.suspend(frame / FPS).then(async () => {
      signal.throwIfAborted(); session.step(); screen.draw(session.draw());
      if (session.game.cueCount()) ensemble.play(session.sounds()); ensemble.follow(session.music());
      await reel.add(new VideoFrame(screen.canvas, { timestamp: microseconds(frame), duration: microseconds(frame + 1) - microseconds(frame) }), { keyFrame: frame % KEY_EVERY === 0 });
      onProgress((frame + 1) / frames); await breath(); if (frame + 1 < frames) at(frame + 1); ac.resume();
    }).catch(no);
    at(0); ac.startRendering().then(ok, no);
  });
}

async function addSound(reel, heard) {
  const all = heard.getChannelData(0);
  for (let i = 0; i < all.length; i += RATE) { const data = all.slice(i, i + RATE); await reel.add(new AudioData({ format: 'f32-planar', sampleRate: RATE, numberOfFrames: data.length, numberOfChannels: 1, timestamp: Math.round(i * 1e6 / RATE), data })); }
}

export async function film({ runtime, read, played, from, to, themes, tried, signal = new AbortController().signal, onProgress = () => { } }) {
  const { code, fingerprint, values } = played, record = played.save(), encoding = await encodings();
  const session = new Session(await Runtime.load(await read(runtime))); await session.load(code, read, fingerprint, values); session.open(record);
  while (!session.seek(from, 24)) { signal.throwIfAborted(); await breath(); }
  const screen = Object.assign(new Screen(document.createElement('canvas')), { themes, tried }); screen.resize(SIZE.width, SIZE.height);
  const pictures = new Reel(VideoEncoder, encoding.picture), sounds = new Reel(AudioEncoder, encoding.sound);
  try {
    await addSound(sounds, await perform(session, screen, pictures, to - from, { signal, onProgress }));
    const [picture, sound] = await Promise.all([pictures.finish(), sounds.finish()]);
    return mp4({ picture: { ...picture, size: SIZE }, sound });
  } finally { pictures.close(); sounds.close(); screen.gl.getExtension('WEBGL_lose_context')?.loseContext(); }
}
