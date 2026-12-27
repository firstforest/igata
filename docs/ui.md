# ゲーム内の画面の書き方

見本は `games/mure/Game/Screen.lean`。`Ui Pick` は、起こせる操作が `Pick` だけの画面。`Look` は `s.screen.draw`、`Step` は `s.screen.pressed i` か、残りの操作も使うなら `s.screen.receive i` を呼ぶ([actions.md](actions.md))。演出の見え方は `Look` だけが渡す。

| 部品 | すること |
|---|---|
| `text` | 文字 |
| `row`、`column` | 横、縦に並べる |
| `frame` | 大きさの決まった枠。中身は真ん中に縦に並ぶ |
| `picture 大きさ fun 中心 => …` | 決まった大きさの場所に、ゲームの絵を描く |
| `button 操作` | 中身の場所のクリックで押せる。`(focused := true)` なら「決める」でも押せる |
| `shortcut 操作 キー` | `button` に、[actions.md](actions.md)の `Press` の操作を足す。キーの名前は `Shortcuts.key` で出す |
| `pad fun 中心からの位置 => 操作` | `button` と同じで、押した場所も受け取る。地図など |
| `anywhere 操作` | どこをクリックしても、「決める」でも押せる |
| `choices (perLine := 4) (gap := 16) 選択中 fun 番号 選択中か => …` | 並んだ札から1つ選ぶ。札の見た目はゲームが書き、向きでの移動と押した判定は部品が持つ |
| `onMove fun 向き => 操作` | 「選択を動かす」を、中身のどの部品よりも先に受ける |
| `posed 見え方` | 中身を動かす。中は押せない。書き方は[motion.md](motion.md) |

画面の隅や端に置くなら、画面の型を `Pinned Pick` にし、`pinned` だけを並べる。`pinned` は、ほかの部品の中には書けない。

```lean
def Phase.Playing.screen (p : Phase.Playing) : Pinned PlayAct Unit := do
  pinned .topLeft (margin := 12) do …
  pinned .topRight (margin := 12) do …
```

置ける所は `topLeft`、`top`、`topRight`、`left`、`center`、`right`、`bottomLeft`、`bottom`、`bottomRight`。

- 押せる場所を字体で変えないため、文字の幅は字数で見積もる。`button` には `frame` を入れる。
- 部品を `Igata/Ui.lean` に足すのは、使う画面ができた時だけ。ゲーム固有の見た目はゲーム側に書く。
