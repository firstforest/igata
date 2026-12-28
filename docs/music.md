# 曲の書き方

見本は `games/mure/Game/Music.lean`。曲も鳴り続ける音も、くり返す `Song` で書き、いまの世界から、鳴らす物の一覧を返す。

```lean
def march : Song MarchLayer := .write 138 (steps := 16) (bars := 2) fun
  | .drums => .loop (every := 1) (.beats kit ["k.h.s.h.k.k.s.h."])
  | .lead => .tune (reed 0.06) [
      "a4 - - - . . c5 - b4 - a4 - e5 - - -",
      "- - - - . . d5 - c5 - b4 - a4 - g4 -"]

def music [Tuning] (w : World) : List Playing :=
  match w.phase with
  | .title _ => [night.play fun _ => 1]
  | .playing s => [march.play fun | .drums => 1 | .lead => if s.battle.hero.level.val ≥ 4 then 1 else 0]

plays music
```

| 書き方 | すること |
|---|---|
| `Song.write 速さ (steps := …) (bars := …)` | 1分の拍数、1小節の印の数、小節の数を決める。1つの印は4分の1拍 |
| `.tune 音色 楽譜` | 音の高さで書く。`a4`、`g#4`、`bb3` は鳴らす、`-` は伸ばす、`.` は休む |
| `.beats 読み方 楽譜` | 1文字を1つの効果音にする。読み方は `Char → Option Sound`、`.` は休む |
| `.loop (every := 小節の数) 部分` | 短い部分を、曲の長さまでくり返す |
| `.silent` | 何も鳴らさない |
| `曲.play 大きさ` | 重なりごとの大きさを、0から1で決める |
| `plays 関数` | 画面で鳴らす |

重なりは `Listed` の型で書く。重なりが1つなら `Unit` を使う。読めない楽譜、長さの合わない小節、重なりの書き忘れは型エラーになる。

## 鳴り方

| 時 | 曲 |
|---|---|
| 前と同じ曲を返す | 続ける。大きさの変化は滑らかにつなぐ |
| 違う曲を返す | 前の曲を小さくして、新しい曲を頭から鳴らす |
| 一時停止、画面を隠す | その場で止まり、続きから鳴らす |
| 巻き戻し、くり返し、記録の再生 | 移った先の世界が返す曲を鳴らす。同じ曲なら、途切れず続ける |
| 動画にする | 動画の始まりの世界が返す曲を、頭から鳴らす |
| 楽譜や速さを直して保存 | 同じ拍から、新しい曲で続ける |

曲のどこを鳴らしているかは、世界にも記録にも入らない。ブラウザの決まりで、最初にキーか画面を押すまでは鳴らない。
