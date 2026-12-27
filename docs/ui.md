# ゲーム内の画面の書き方

見本は `games/mure/Game/Screen.lean`。`Ui Pick` は、起こせる操作が `Pick` だけの画面。`Look` は `s.screen.draw`、`Step` は `s.screen.pressed i` を呼ぶ。演出の見え方は `Look` だけが渡す。

| 部品 | すること |
|---|---|
| `text` | 文字 |
| `row`、`column` | 横、縦に並べる |
| `frame` | 大きさの決まった枠。中身は真ん中に縦に並ぶ |
| `picture 大きさ fun 中心 => …` | 決まった大きさの場所に、ゲームの絵を描く |
| `button 操作 キー` | 中身の場所のクリックか、`キー` で押せる。`キー` は[controls.md](controls.md)の操作。`Pointer` の操作を入れると、どこをクリックしても押せる |
| `onKey 操作 キー` | 中身のどの部品よりも先に、`キー` を受ける |
| `posed 見え方` | 中身を動かす。中は押せない。書き方は[motion.md](motion.md) |

- 押せる場所を字体で変えないため、文字の幅は字数で見積もる。`button` には `frame` を入れる。
- 部品を `Igata/Ui.lean` に足すのは、使う画面ができた時だけ。ゲーム固有の見た目はゲーム側に書く。
