const css = v => '#' + v.toString(16).padStart(6, '0');
const make = (tag, props = {}, ...inner) => { const e = Object.assign(document.createElement(tag), props); e.append(...inner); return e; };

export class Wardrobe {
  palette = { roles: [], themes: [] }; #drafts = new Map(); #tried = null; #worn = 0; #shown = null;
  constructor({ box, screen, repaint, send }) { this.box = box; this.screen = screen; this.repaint = repaint; this.send = send; }

  adopt(palette) {
    this.palette = palette;
    for (const [name, draft] of this.#drafts) {
      const theme = palette.themes.find(t => t.name === name); palette.roles.forEach((r, i) => { if (theme?.colors[i] === draft[r.name]) delete draft[r.name]; });
      for (const role of Object.keys(draft)) if (!palette.roles.some(r => r.name === role)) delete draft[role];
      if (!theme || !Object.keys(draft).length) this.#drafts.delete(name);
    }
    if (!palette.themes.some(t => t.name === this.#tried)) this.#tried = null;
    this.#paintScreen(); this.show();
  }
  follow() { if (this.screen.worn !== this.#worn) { this.#worn = this.screen.worn; this.show(); } }

  get #current() { return this.palette.themes.find(t => t.name === this.#tried) ?? this.palette.themes[this.#worn]; }
  #colorsOf(theme) { const draft = this.#drafts.get(theme.name) ?? {}; return theme.colors.map((c, i) => draft[this.palette.roles[i].name] ?? c); }
  #paintScreen() { this.screen.themes = this.palette.themes.map(t => this.#colorsOf(t)); const at = this.palette.themes.findIndex(t => t.name === this.#tried); this.screen.tried = at < 0 ? null : at; }
  #changed() { this.#paintScreen(); this.repaint(); }

  #chip(theme) {
    const strip = make('span', { className: 'strip' }, ...this.#colorsOf(theme).map(c => { const s = make('i'); s.style.background = css(c); return s; }));
    const chip = make('button', { className: 'theme', title: 'ゲームの状態を変えずに、この配色で見る。もう一度押すと戻る' }, theme.label, strip);
    chip.setAttribute('aria-pressed', theme === this.#current);
    chip.onclick = () => { this.#tried = this.#tried === theme.name ? null : theme.name; this.#changed(); this.show(); }; return chip;
  }
  #ink(theme, role, color) {
    const input = make('input', { type: 'color', value: css(color) });
    input.oninput = () => { this.#drafts.set(theme.name, { ...this.#drafts.get(theme.name), [role.name]: parseInt(input.value.slice(1), 16) }); this.#changed(); this.#refreshStrips(); };
    return make('label', { className: 'knob paint' }, role.label, input);
  }
  #refreshStrips() { this.box.querySelector('.themes').replaceChildren(...this.palette.themes.map(t => this.#chip(t))); this.#allowSaving(); }
  #allowSaving() { const drafted = this.#drafts.has(this.#current.name); for (const b of this.box.querySelectorAll('.drafted')) b.disabled = !drafted; }

  show() {
    const theme = this.#current; this.box.hidden = !theme; if (!theme) return;
    const { roles } = this.palette, colors = this.#colorsOf(theme), named = (list = colors) => Object.fromEntries(roles.map((r, i) => [r.name, list[i]]));
    const save = make('button', { className: 'dev drafted', textContent: 'この色を保存' }), undo = make('button', { className: 'drafted', textContent: '色を戻す' });
    save.onclick = () => this.send('/palette', { theme: theme.name, colors: this.#drafts.get(theme.name) });
    undo.onclick = () => { this.#drafts.delete(theme.name); this.#changed(); this.show(); };
    const label = make('input', { type: 'text', placeholder: '例: 雪原' }), add = make('button', { textContent: '足す' });
    add.onclick = async () => { const made = label.value.trim() && await this.send('/theme', { label: label.value, colors: named(this.#colorsOf(theme)) }); if (made) label.value = ''; };
    this.box.replaceChildren(make('h2', { textContent: '配色' }), make('div', { className: 'themes' }), ...roles.map((r, i) => this.#ink(theme, r, colors[i])),
      make('div', { className: 'row' }, save, undo), make('div', { className: 'row dev adding' }, make('label', {}, '新しい配色の名前', label), add));
    this.#refreshStrips();
  }
}
