const MEDIA = 48000, ascii = s => Uint8Array.from(s, c => c.charCodeAt(0));
const u8 = (...v) => Uint8Array.from(v), u16 = (...v) => u8(...v.flatMap(n => [n >>> 8, n])), u32 = (...v) => u8(...v.flatMap(n => [n >>> 24, n >>> 16, n >>> 8, n]));
const join = parts => { const all = new Uint8Array(parts.reduce((n, p) => n + p.length, 0)); let at = 0; for (const p of parts) { all.set(p, at); at += p.length; } return all; };
const box = (name, ...parts) => { const inner = join(parts); return join([u32(inner.length + 8), ascii(name), inner]); };
const full = (name, flags, ...parts) => box(name, u32(flags), ...parts);
const table = (name, rows) => full(name, 0, u32(rows.length), ...rows.map(r => u32(...r)));
const MATRIX = u32(0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000);
const bytesOf = b => ArrayBuffer.isView(b) ? new Uint8Array(b.buffer, b.byteOffset, b.byteLength) : new Uint8Array(b);

const primaries = { bt709: 1, bt470bg: 5, smpte170m: 6 }, transfers = { ...primaries, 'iec61966-2-1': 13 }, matrices = { rgb: 0, ...primaries };
const colorBox = ({ primaries: p, transfer: t, matrix: m, fullRange }) => box('colr', ascii('nclx'), u16(primaries[p] ?? 2, transfers[t] ?? 2, matrices[m] ?? 2), u8(fullRange ? 128 : 0));
const pictureEntry = ({ description, colorSpace }, { width, height }) => box('avc1', new Uint8Array(6), u16(1), new Uint8Array(16), u16(width, height), u32(0x480000, 0x480000, 0), u16(1), new Uint8Array(32), u16(24, 0xffff),
  box('avcC', bytesOf(description)), ...colorSpace ? [colorBox(colorSpace)] : []);

const described = (tag, ...parts) => { const inner = join(parts), n = inner.length; return join([u8(tag, n >>> 21 | 128, n >>> 14 | 128, n >>> 7 | 128, n & 127), inner]); };
const aacBox = config => full('esds', 0, described(3, u16(1), u8(0), described(4, u8(0x40, 0x15, 0, 0, 0), u32(0, 0), described(5, bytesOf(config))), described(6, u8(2))));
const OPUS_PRE_SKIP = 312;
function opusBox(head, channels) {
  const preSkip = head ? new DataView(bytesOf(head).slice().buffer).getUint16(10, true) : OPUS_PRE_SKIP;
  return box('dOps', u8(0, channels), u16(preSkip), u32(MEDIA), u16(0), u8(0));
}
function soundEntry({ codec, description, numberOfChannels }) {
  const aac = codec.startsWith('mp4a');
  return box(aac ? 'mp4a' : 'Opus', new Uint8Array(6), u16(1), u32(0, 0), u16(numberOfChannels, 16, 0, 0), u32(MEDIA * 65536), aac ? aacBox(description) : opusBox(description, numberOfChannels));
}

const ticksOf = microseconds => Math.round(microseconds * MEDIA / 1e6);
function runsOf(values) { const runs = []; for (const v of values) { const l = runs.at(-1); if (l?.[1] === v) l[0]++; else runs.push([1, v]); } return runs; }
function bySecond(samples) { const groups = []; for (const s of samples) (groups[Math.floor(s.timestamp / 1e6)] ??= []).push(s); return groups.flatMap((group, second) => [{ second, group }]); }

function track(id, { samples, chunks, entry, picture }, offsetOf) {
  const lengths = samples.map(s => ticksOf(s.timestamp + s.duration) - ticksOf(s.timestamp)), length = lengths.reduce((a, b) => a + b, 0), keys = samples.flatMap((s, i) => s.key ? [[i + 1]] : []);
  return box('trak',
    full('tkhd', 3, u32(0, 0, id, 0, length, 0, 0), u16(0, 0, picture ? 0 : 0x100, 0), MATRIX, u32((picture?.width ?? 0) * 65536, (picture?.height ?? 0) * 65536)),
    box('mdia', full('mdhd', 0, u32(0, 0, MEDIA, length), u16(0x55c4, 0)), full('hdlr', 0, u32(0), ascii(picture ? 'vide' : 'soun'), u32(0, 0, 0), u8(0)),
      box('minf', picture ? full('vmhd', 1, u32(0, 0)) : full('smhd', 0, u32(0)), box('dinf', full('dref', 0, u32(1), full('url ', 1))),
        box('stbl', full('stsd', 0, u32(1), entry), table('stts', runsOf(lengths)), ...picture ? [table('stss', keys)] : [],
          table('stsc', chunks.map((c, i) => [i + 1, c.group.length, 1])), full('stsz', 0, u32(0, samples.length), join(samples.map(s => u32(s.data.length)))), table('stco', chunks.map(c => [offsetOf(c)]))))));
}

export const sampleOf = chunk => { const data = new Uint8Array(chunk.byteLength); chunk.copyTo(data); return { data, key: chunk.type === 'key', timestamp: chunk.timestamp, duration: chunk.duration }; };

export function mp4({ picture, sound }) {
  const tracks = [{ ...picture, entry: pictureEntry(picture.config, picture.size), picture: picture.size }, { ...sound, entry: soundEntry(sound.config) }].map(t => ({ ...t, chunks: bySecond(t.samples) }));
  const order = tracks.flatMap(t => t.chunks).sort((a, b) => a.second - b.second), length = Math.max(...tracks.map(t => ticksOf(t.samples.at(-1).timestamp + t.samples.at(-1).duration)));
  const kind = box('ftyp', ascii('isom'), u32(512), ascii('isomavc1mp42')), sizeOf = c => c.group.reduce((n, s) => n + s.data.length, 0);
  const index = offsetOf => box('moov', full('mvhd', 0, u32(0, 0, MEDIA, length, 0x10000), u16(0x100, 0), u32(0, 0), MATRIX, new Uint8Array(24), u32(tracks.length + 1)), ...tracks.map((t, i) => track(i + 1, t, offsetOf)));
  const offsets = new Map(); let at = kind.length + index(() => 0).length + 8; const start = at; for (const c of order) { offsets.set(c, at); at += sizeOf(c); }
  return new Blob([kind, index(c => offsets.get(c)), u32(at - start + 8), ascii('mdat'), ...order.flatMap(c => c.group.map(s => s.data))], { type: 'video/mp4' });
}
