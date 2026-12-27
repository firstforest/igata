# 地図の書き方

見本は `games/katamuki/Game/Board.lean` と `Level.lean`、`games/pyon/Game/Course.lean`。地図は文字列の並びで書く。読めない地図は、その行と文字の位置に型エラーが出る。

```lean
def read (map : List String) : Reading Room := do
  let chart ← Chart.read 8 6 map
  let tiles ← chart.cells tileOf
  let door ← chart.only 'D' "扉"
  if door.2.val = 0 then throw (.mark door.2 door.1 "扉は、一番上の行に置けない")
  return { tiles, door }

def draw (map : List String) (readable : (read map).sound := by read_map) : Room := (read map).get readable
```

| 書き方 | すること |
|---|---|
| `Chart.read 横 縦 map` | 大きさを確かめる |
| `chart.cells 読み方` | 1文字ずつ読み、行の順に並べる。読み方は `Char → Option 升` |
| `chart.spots 印` | 印のある場所を、`(横, 縦)` ですべて返す |
| `chart.only 印 名前` | 1つだけある印の場所を返す |
| `throw (.mark 行 文字 理由)`、`.line 行 理由`、`.whole 理由` | ゲームの決まりに合わない所を知らせる。行と文字は0から数える |
