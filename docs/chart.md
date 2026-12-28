# 地図の書き方

見本は `games/katamuki/Game/Board.lean` と `Level.lean`、`games/pyon/Game/Course.lean`。地図は文字列の並びで書く。読めない地図は、その行と文字の位置に型エラーが出る。

```lean
def read (map : List String) : Reading Room := do
  let chart ← Chart.read 8 6 map
  let tiles ← chart.tiles tileOf
  let door ← chart.only 'D' "扉"
  if door.y.val = 0 then throw (.mark door.y door.x "扉は、一番上の行に置けない")
  return { tiles, door }

def draw (map : List String) (readable : (read map).sound := by read_map) : Room := (read map).get readable
```

| 書き方 | すること |
|---|---|
| `Chart.read 横 縦 map` | 大きさを確かめる |
| `chart.cells 読み方` | 1文字ずつ読み、行の順に並べる。読み方は `Char → Option マス` |
| `chart.tiles 読み方` | 1文字ずつ読み、マスで引ける `Tiles` にする |
| `chart.spots 印` | 印のあるマスを、すべて返す |
| `chart.only 印 名前` | 1つだけある印のマスを返す |
| `throw (.mark 行 文字 理由)`、`.line 行 理由`、`.whole 理由` | ゲームの決まりに合わない所を知らせる。行と文字は0から数える |

## マス目で表すマップ

見本は `games/toride/Game/Land.lean` と `Paint.lean`。マスの種類は `inductive`、性質は種類からの関数で書く。

```lean
inductive Ground
  | grass
  | rock

def Ground.isOpen : Ground → Bool | .grass => true | .rock => false

def land : TileMap cols rows Ground := { tileSize := 36, tiles := room.tiles }
```

描き方は、見た目の側に、種類ごとに書く。`_` でまとめないと、種類を足した時に、書き忘れた所が型エラーになる。

```lean
def Ground.draw (s : Spot cols rows) : Ground → Draw Unit
  | .grass => pure ()
  | .rock => box (land.center s) ⟨36, 36⟩ stone

land.draw camera.shown fun s ground => ground.draw s
```

| 書き方 | すること |
|---|---|
| `land[s]`、`land.at p` | マス `s` の、場所 `p` の種類 |
| `land.under p`、`land.center s` | 場所からマス、マスから真ん中の場所。外の場所は、一番近い端のマスになる |
| `land.area` | 全体の広さ |
| `land.draw 範囲 描き方` | 範囲に掛かるマスと、その外側の1マスを描く |
| `s.beside 横 縦` | ずらしたマス。地図の外なら `none` |
| `Spot.all` | すべてのマス |
| `Tiles.fill 値`、`.ofFn 関数`、`tiles[s]`、`tiles.set s 値` | マスごとの表。道の長さのように、地形でない物にも使う |
