# 色の書き方

実装例は `games/katamuki/Game/Palette.lean`。`palette` に色の役割を、`themes` に役割ごとの色を書く。

```lean
/-- 色の役割 -/
palette where
  /-- 背景 -/
  ground
  /-- 文字 -/
  paper

/-- 配色 -/
themes Theme where
  /-- 夜 -/
  night where
    ground := 0x171a2b
    paper := 0xf4f1e8
  /-- 砂浜 -/
  beach where
    ground := 0xf3e7cf
    paper := 0x3d2c20
```

- 役割は `Color` として、名前だけで使える。`circle p 5 paper`
- テーマに書いていない役割があるとき、定義していない役割を使ったとき、役割やテーマに表示名がないときは、エラーになる。
- 数値で色を作ったり、2色を混ぜたりすると、型エラーになる。`fade` と `posed` で半透明にすることはできる。
- 色は、Lospecなどで公開されているパレットから採り、テーマの名前をパレットの名前にする。実装例は `games/bunnage/Game/Palette.lean`。
- 影やハイライトは、役割にするか、`ink.fade 0.4` のように透かした色を重ねる。

## ゲーム内で切り替える

`Theme` は規則で扱う値で、色の数値は持たない。`World` に置き、`renderIn` に渡す。

```lean
@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn w.kept.theme (drawWorld w)
```

| 書き方 | 内容 |
|---|---|
| `theme.next` | 次のテーマ。最後の次は最初に戻る |
| `theme.label` | 表示名 |
| `Listed.all` | すべてのテーマ |

`Theme` は `Savable` なので、`saves` で選ぶフィールドに入れれば保存される。保存したテーマが削除されていたら、最初のテーマで始まる。

## 画面で色を変更する

`dev` の「配色」で、ゲームの状態を変えずにテーマの見比べと色の変更ができる。「この色を保存」はLeanのファイルを書き換える。「足す」は、現在表示している色で、新しいテーマを `themes` の最後に追加する。
