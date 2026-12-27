# ゲーム内の画面の書き方

見本は `games/mure/Game/Screen.lean`。`Ui Pick` は、起こせる操作が `Pick` だけの画面。`Look` は `s.screen.draw`、`Step` は `s.screen.pressed i` を呼ぶ。動く画面は、演出の経過を受け取る。

| 部品 | すること |
|---|---|
| `text` | 文字 |
| `row`、`column` | 横、縦に並べる |
| `frame` | 大きさの決まった枠。中身は真ん中に縦に並ぶ |
| `button 操作 キー` | 中身の場所のクリックか、`キー` で押せる。`.fire` を入れると、どこをクリックしても押せる |
| `moving 動き 経過 押せる時` | 中身を、押せる場所ごと動かす。書き方は[motion.md](motion.md) |

- 押せる場所を字体で変えないため、文字の幅は字数で見積もる。`button` には `frame` を入れる。
- 部品を `Igata/Ui.lean` に足すのは、使う画面ができた時だけ。ゲーム固有の見た目はゲーム側に書く。
