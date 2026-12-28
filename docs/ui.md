# ゲーム内UIの書き方

実装例は `games/mure/Game/Screen.lean`。`Ui Pick` は、`Pick` 型の操作だけを起こせるUI。`Look` は `s.screen.draw`、`Step` は `s.screen.pressed i` か、ゲームの操作も使うなら `s.screen.receive i` を呼ぶ([actions.md](actions.md))。アニメーション用の `posed` の値は、`Look` からだけ渡す。

| 部品 | 内容 |
|---|---|
| `text` | 文字 |
| `row`、`column` | 横、縦に並べる |
| `frame` | 大きさを固定した枠。中身は中央に縦に並ぶ |
| `picture 大きさ fun 中心 => …` | 決まった大きさの場所に、ゲームの絵を描く |
| `button 操作` | 中身をクリックすると押せる。`(focused := true)` なら、決定キーでも押せる |
| `shortcut 操作 キー` | `button` に、[actions.md](actions.md)の `Press` の操作をショートカットとして割り当てる。キーの名前は `Shortcuts.key` で取得する |
| `pad fun 中心からの位置 => 操作` | `button` と同じで、押した場所も受け取る。地図など |
| `anywhere 操作` | どこをクリックしても、決定キーでも押せる |
| `choices (perLine := 4) (gap := 16) 選択中 fun 番号 選択中か => …` | 並んだ選択肢から1つ選ぶ。選択肢の見た目はゲーム側で書き、選択の移動とクリックの判定は部品が処理する |
| `onMove fun 向き => 操作` | 選択の移動を、中のどの部品よりも先に受け取る |
| `posed 見え方` | 中身をアニメーションさせる。中のボタンは押せない。書き方は[motion.md](motion.md) |

画面の隅や端に置くなら、画面の型を `Pinned Pick` にし、`pinned` だけを並べる。`pinned` は、ほかの部品の中には書けない。

```lean
def Phase.Playing.screen (p : Phase.Playing) : Pinned PlayAct Unit := do
  pinned .topLeft (margin := 12) do …
  pinned .topRight (margin := 12) do …
```

置ける位置は `topLeft`、`top`、`topRight`、`left`、`center`、`right`、`bottomLeft`、`bottom`、`bottomRight`。

- クリックできる範囲がフォントによって変わらないよう、文字の幅は文字数から見積もる。`button` の中には `frame` を入れる。
- 部品を `Igata/Ui.lean` に追加するのは、実際に使う画面ができたときだけ。ゲーム固有の見た目はゲーム側に書く。
