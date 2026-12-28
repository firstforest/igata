# ゲームを足す

`games/名前/Game/` に `.lean` を置き、命令に `--game 名前` を付けます。エンジンとの約束は次だけです。

| 名前 | 型 |
|---|---|
| `Game.Tuning` | `tuning` で書く |
| `Game.Action` | `actions` で書く |
| `Game.World`、`Game.Cue` | 自由 |
| `Game.init` | `UInt32 → World` |
| `Game.step` | `[Tuning] → World → Input → World × Array Cue` |
| `Game.look` | `[Tuning] → World → FloatArray` |
| `Game.heard` | `Array Cue → FloatArray` |
| `Game.dump` | `World → String` |

ページを閉じても残す物は、`saves World.欄` で選びます。鳴らし続ける曲は、`plays 関数` で選びます。

関数には、`games/mure/` と同じ `@[export …]` を付けます。`[Tuning]` は、つまみを使わなくても書きます。
