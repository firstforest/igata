# 地図の書き方

実装例は `games/katamuki/Game/Board.lean` と `Level.lean`、`games/pyon/Game/Course.lean`。地図は文字列のリストで書く。書き方を間違えると、その行と文字の位置に型エラーが出る。

```lean
def read (map : List String) : Reading Room := do
  let chart ← Chart.read 8 6 map
  let tiles ← chart.tiles tileOf
  let door ← chart.only 'D' "扉"
  if door.y.val = 0 then throw (.mark door.y door.x "扉は、一番上の行に置けない")
  return { tiles, door }

def draw (map : List String) (readable : (read map).sound := by read_map) : Room := (read map).get readable
```

| 書き方 | 内容 |
|---|---|
| `Chart.read 横 縦 map` | 大きさを確認する |
| `chart.cells 読み方` | 1文字ずつ読み、行の順に並べる。読み方は `Char → Option マス` |
| `chart.tiles 読み方` | 1文字ずつ読み、マスの位置で参照できる `Tiles` にする |
| `chart.spots 印` | 印のあるマスを、すべて返す |
| `chart.only 印 名前` | 印のあるマスがちょうど1つあることを確認して返す |
| `throw (.mark 行 文字 理由)`、`.line 行 理由`、`.whole 理由` | ゲームの条件に合わない箇所をエラーとして報告する。行と文字は0から数える |

## マス目で表すマップ

実装例は `games/toride/Game/Land.lean` と `Paint.lean`。マスの種類は `inductive`、種類ごとの性質は関数で書く。

```lean
inductive Ground
  | grass
  | rock

def Ground.isOpen : Ground → Bool | .grass => true | .rock => false

def land : TileMap cols rows Ground := { tileSize := 36, tiles := room.tiles }
```

描き方は、描画側のファイルに種類ごとに書く。`_` でまとめずに書いておくと、種類を追加したときに、書き忘れた箇所が型エラーになる。

```lean
def Ground.sketch (s : Spot cols rows) : Ground → Sketch Unit
  | .grass => pure ()
  | .rock => box (land.center s) ⟨36, 36⟩ stone

land.draw camera.shown fun s ground => freehand (ground.sketch s)
```

| 書き方 | 内容 |
|---|---|
| `land[s]`、`land.at p` | マス `s` の種類、座標 `p` にあるマスの種類 |
| `land.under p`、`land.center s` | 座標からマスへの変換と、マスの中央の座標。地図の外の座標は、一番近い端のマスになる |
| `land.area` | 全体の広さ |
| `land.draw 範囲 描き方` | 範囲に重なるマスと、その外側1マス分を描画する |
| `s.beside 横 縦` | 指定した分だけ離れたマス。地図の外なら `none` |
| `Spot.all` | すべてのマス |
| `Tiles.fill 値`、`.ofFn 関数`、`tiles[s]`、`tiles.set s 値` | マスごとの値の表。経路の長さのように、地形でないものにも使う |
