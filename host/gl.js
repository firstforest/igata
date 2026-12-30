export const W = 960, H = 540;
const STRIDE = 16, CELL = 10;

const vertex = `#version 300 es
layout(location=0) in vec4 box; layout(location=1) in vec4 form; layout(location=2) in vec4 color; layout(location=3) in vec4 uv;
uniform vec2 size; uniform float unit;
out vec2 p; out vec2 st; flat out vec4 vbox; flat out vec4 vform; flat out vec4 vcolor;
void main() {
  vec2 c = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2.0 - 1.0;
  float pad = form.w >= 2.0 ? 0.0 : 1.5 * unit;
  vec2 q = c * (box.zw + pad); p = q; st = mix(uv.xy, uv.zw, c * 0.5 + 0.5);
  float s = sin(form.x), k = cos(form.x);
  vec2 at = box.xy + vec2(q.x * k - q.y * s, q.x * s + q.y * k);
  gl_Position = vec4(at / size * vec2(2.0, -2.0) + vec2(-1.0, 1.0), 0.0, 1.0);
  vbox = box; vform = form; vcolor = color;
}`;
const fragment = `#version 300 es
precision highp float; precision highp sampler2DArray;
in vec2 p; in vec2 st; flat in vec4 vbox; flat in vec4 vform; flat in vec4 vcolor;
uniform sampler2D glyphs; uniform sampler2DArray pictures; uniform float unit; out vec4 o;
void main() {
  if (vform.w == 8.0) { vec4 c = texture(pictures, vec3(st, vform.z)); o = mix(c, vec4(vcolor.rgb * c.a, c.a), vform.y) * vcolor.a; return; }
  float a;
  if (vform.w == 2.0) a = texture(glyphs, st).a;
  else {
    float d;
    if (vform.w == 1.0) {
      float an = 3.14159265 / vform.y, t = mod(atan(p.y, p.x), 2.0 * an) - an;
      d = length(p) * cos(t) - vbox.z * cos(an);
    } else {
      float r = min(vform.y, min(vbox.z, vbox.w));
      vec2 q = abs(p) - vbox.zw + r; d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    }
    if (vform.z > 0.0) d = abs(d + vform.z * 0.5) - vform.z * 0.5;
    a = clamp(0.5 - d / unit, 0.0, 1.0);
  }
  a *= vcolor.a; o = vec4(vcolor.rgb * a, a);
}`;

class Glyphs {
  constructor(gl) {
    this.gl = gl; this.canvas = document.createElement('canvas'); this.canvas.width = this.canvas.height = 2048;
    this.c = this.canvas.getContext('2d', { willReadFrequently: true }); this.tex = gl.createTexture(); this.reset();
  }
  reset() { this.map = new Map(); this.x = this.y = this.row = 0; this.c.clearRect(0, 0, 2048, 2048); this.dirty = true; }
  get(code, px) {
    const size = px <= 20 ? 20 : px <= 40 ? 40 : px <= 80 ? 80 : 160, key = code * 4 + Math.log2(size / 20);
    let g = this.map.get(key); if (g) return g;
    const ch = String.fromCodePoint(code); this.c.font = `600 ${size}px "Hiragino Sans","Yu Gothic UI","Noto Sans CJK JP",system-ui,sans-serif`;
    const w = this.c.measureText(ch).width, bw = Math.ceil(w) + 4, bh = Math.ceil(size * 1.4);
    if (this.x + bw > 2048) { this.x = 0; this.y += this.row + 2; this.row = 0; }
    if (this.y + bh > 2048) this.reset();
    this.c.textBaseline = 'middle'; this.c.fillStyle = '#fff'; this.c.fillText(ch, this.x + 2, this.y + bh / 2);
    g = { u0: this.x / 2048, v0: this.y / 2048, u1: (this.x + bw) / 2048, v1: (this.y + bh) / 2048, w: w / size, bw: bw / size, bh: bh / size };
    this.x += bw + 2; this.row = Math.max(this.row, bh); this.map.set(key, g); this.dirty = true; return g;
  }
  upload() {
    const { gl } = this; gl.bindTexture(gl.TEXTURE_2D, this.tex); if (!this.dirty) return; this.dirty = false;
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, this.canvas); gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  }
}

class Sheet {
  constructor(gl) { this.gl = gl; this.tex = gl.createTexture(); this.show({ sheets: [], frames: [] }); }
  show(album) { this.album = album; this.dirty = album.sheets.length > 0; }
  upload() {
    const { gl } = this, all = gl.TEXTURE_2D_ARRAY; gl.activeTexture(gl.TEXTURE1); gl.bindTexture(all, this.tex);
    if (this.dirty) {
      const { sheets } = this.album, side = sheets[0].width; this.dirty = false;
      gl.texImage3D(all, 0, gl.RGBA8, side, side, sheets.length, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
      gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); sheets.forEach((sheet, layer) => gl.texSubImage3D(all, 0, 0, 0, layer, side, side, 1, gl.RGBA, gl.UNSIGNED_BYTE, sheet)); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false);
      gl.texParameteri(all, gl.TEXTURE_MAX_LEVEL, 4); gl.generateMipmap(all);
      gl.texParameteri(all, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(all, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    }
    gl.activeTexture(gl.TEXTURE0);
  }
}

export class Screen {
  constructor(canvas, { seeThrough = false } = {}) {
    this.canvas = canvas; this.seeThrough = seeThrough; const gl = this.gl = canvas.getContext('webgl2', { antialias: false, alpha: seeThrough, preserveDrawingBuffer: true });
    if (!gl) throw new Error('WebGL2が使えません');
    const p = this.program = gl.createProgram();
    for (const [t, s] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) { const h = gl.createShader(t); gl.shaderSource(h, s); gl.compileShader(h); if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(h)); gl.attachShader(p, h); }
    gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
    gl.useProgram(p); this.size = gl.getUniformLocation(p, 'size'); this.unit = gl.getUniformLocation(p, 'unit'); gl.uniform1i(gl.getUniformLocation(p, 'pictures'), 1);
    this.buffer = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, this.buffer);
    for (let i = 0; i < 4; i++) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 4, gl.FLOAT, false, STRIDE * 4, i * 16); gl.vertexAttribDivisor(i, 1); }
    gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    this.glyphs = new Glyphs(gl); this.sheet = new Sheet(gl); this.data = new Float32Array(STRIDE * 4096); this.pressAreas = [];
    this.themes = []; this.boxes = []; this.worn = 0; this.tried = null;
  }
  get album() { return this.sheet.album; }
  set album(album) { this.sheet.show(album); }
  overPressArea(p) { return this.pressAreas.some(s => Math.abs(p.x - s.x) < s.w && Math.abs(p.y - s.y) < s.h); }
  resize(w, h) { if (this.canvas.width !== w || this.canvas.height !== h) { this.canvas.width = w; this.canvas.height = h; } }

  draw(b) {
    const { gl } = this, scale = this.canvas.width / W; this.pressAreas = []; let clear = [0, 0, 0];
    let d = this.data, o = 0, cx = W / 2, cy = H / 2, zoom = 1; const outer = []; let ink = [];
    const room = n => { if (o + n * STRIDE > d.length) { const e = new Float32Array(Math.max(d.length * 2, o + n * STRIDE)); e.set(d); this.data = d = e; } };
    for (let i = 0; i < b.length; i += CELL) {
      const kind = b[i], rgb = ink[b[i + 8]];
      if (kind === 7) { this.worn = b[i + 1]; ink = this.themes[this.tried ?? this.worn] ?? []; continue; }
      if (kind === 3) { outer.push([cx, cy, zoom]); cx = b[i + 1]; cy = b[i + 2]; zoom = b[i + 3]; continue; }
      if (kind === 6) { [cx, cy, zoom] = outer.pop(); continue; }
      if (kind === 4) { clear = [(rgb >>> 16) / 255, (rgb >>> 8 & 255) / 255, (rgb & 255) / 255]; o = 0; continue; }
      if (kind === 9) continue;
      if (kind === 5) { this.pressAreas.push({ x: b[i + 1], y: b[i + 2], w: b[i + 3], h: b[i + 4] }); continue; }
      const x = (b[i + 1] - cx) * zoom + W / 2, y = (b[i + 2] - cy) * zoom + H / 2, r = (rgb >>> 16) / 255, g = (rgb >>> 8 & 255) / 255, bl = (rgb & 255) / 255, a = b[i + 9];
      if (kind === 8) {
        const frame = this.album.frames[b[i + 6]], box = this.boxes[b[i + 6]]; if (!frame || !box) continue;
        const size = b[i + 3] * zoom, side = Math.sign(b[i + 4]), stretch = Math.abs(b[i + 4]), tall = (box.bottom - box.top) * size / 2, h = tall * stretch, w = tall * frame.aspect / stretch, [left, right] = side < 0 ? [frame.u1, frame.u0] : [frame.u0, frame.u1];
        const dyed = b[i + CELL] === 9, dye = dyed ? ink[b[i + CELL + 8]] : 0, turn = b[i + 5], cos = Math.cos(turn), sin = Math.sin(turn), aside = side * (box.left + box.right) / 2 * size, down = box.bottom * size - h;
        room(1); d.set([x + aside * cos - down * sin, y + aside * sin + down * cos, w, h, turn, dyed ? b[i + CELL + 9] : 0, frame.layer, kind, (dye >>> 16) / 255, (dye >>> 8 & 255) / 255, (dye & 255) / 255, a, left, frame.v0, right, frame.v1], o); o += STRIDE; i += b[i + 7]; continue;
      }
      if (kind === 2) {
        const size = b[i + 3] * zoom, n = b[i + 4], list = []; let w = 0;
        for (let k = 0; k < n; k++) { const q = this.glyphs.get(b[i + CELL + k], size * scale); list.push(q); w += q.w; }
        let at = x - w * size * b[i + 5] / 2; room(n);
        for (const q of list) {
          d.set([at + q.w * size / 2, y, q.bw * size / 2, q.bh * size / 2, 0, 0, 0, 2, r, g, bl, a, q.u0, q.v0, q.u1, q.v1], o); o += STRIDE; at += q.w * size;
        }
        i += Math.ceil(n / CELL) * CELL; continue;
      }
      room(1);
      d[o] = x; d[o + 1] = y; d[o + 2] = b[i + 3] * zoom; d[o + 3] = b[i + 4] * zoom; d[o + 4] = b[i + 5];
      d[o + 5] = kind === 1 ? b[i + 6] : b[i + 6] * zoom; d[o + 6] = b[i + 7] * zoom; d[o + 7] = kind;
      d[o + 8] = r; d[o + 9] = g; d[o + 10] = bl; d[o + 11] = a; o += STRIDE;
    }
    gl.viewport(0, 0, this.canvas.width, this.canvas.height); gl.clearColor(...clear, this.seeThrough ? 0 : 1); gl.clear(gl.COLOR_BUFFER_BIT);
    this.sheet.upload(); this.glyphs.upload(); gl.uniform2f(this.size, W, H); gl.uniform1f(this.unit, 1 / scale);
    gl.bufferData(gl.ARRAY_BUFFER, d.subarray(0, o), gl.STREAM_DRAW); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, o / STRIDE);
    this.shapes = o / STRIDE;
  }
}
