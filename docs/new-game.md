# ゲームの追加方法

`games/名前/Game/` に `.lean` ファイルを置き、コマンドに `--game 名前` を付けて実行します。エンジンから使うため、次の名前と型で定義する必要があります。

| 名前 | 型 |
|---|---|
| `Game.Tuning` | `tuning` で書く |
| `Game.Action` | `actions` で書く |
| `Game.World`、`Game.Cue` | 自由に決められる |
| `Game.init` | `UInt32 → World` |
| `Game.step` | `[Tuning] → World → Input → World × Array Cue` |
| `Game.look` | `[Tuning] → World → FloatArray` |
| `Game.heard` | `Array Cue → FloatArray` |
| `Game.dump` | `World → String` |

ページを閉じても残すデータは `saves World.フィールド名` で、再生する曲は `plays 関数名` で、登場する絵は `pictures` で指定します。`pictures` に並べない図形は、`freehand` で囲まないとエラーになります([絵の描き方](picture.md))。

`dev` の画面の「一覧の画像にする」で、いま映っている画面が `thumbnail.png` に保存され、公開ページの一覧に出ます。

関数には、`games/mure/` と同じ `@[export …]` を付けます。`[Tuning]` は、調整値を使わない関数にも必要です。
