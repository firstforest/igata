# ゲーム内の画面の書き方

見本は `games/mure/Game/Screen.lean`。画面を1つの値として書き、描画と、押された場所の判定を、同じ値から作る。

```lean
def Phase.Choosing.screen (c : Phase.Choosing) : Ui Pick Unit :=
  column (gap := 48) do
    text "強化をえらぶ" 34 gold
    row (gap := 30) do
      for pick in (Listed.all : Array Pick) do card pick (c.offers.get pick)
```

- `Ui Pick` は、起こせる操作が `Pick` だけの画面。ほかの操作を置くと型エラーになる。
- 場面の状態から作る。`Look` は `s.screen.draw`、`Step` は `s.screen.pressed i` を呼ぶ。
- 状態を変えるのは `Step` だけ。画面は、押された操作を返すところまで。

| 部品 | すること |
|---|---|
| `text 文字 大きさ 色` | 文字 |
| `row`、`column` | 横、縦に並べる。`gap` は間 |
| `frame 大きさ 地の色 縁の色` | 枠。中身は真ん中に縦に並ぶ |
| `button 操作 キー` | 中身の場所のクリックか、`キー` で押せる。中に別の `button` は置けない |

- 全体は画面の真ん中に置かれる。
- キーに `.fire` を入れると、どこをクリックしても押せる。
- 押せる場所が字体で変わらないように、文字の幅は字数で見積もる。`button` には、幅の決まる `frame` を入れる。
- ゲーム固有の見た目(強化カードなど)は、部品を組み合わせてゲーム側に書く。部品を `Igata/Ui.lean` に足すのは、使う画面ができた時だけ。
