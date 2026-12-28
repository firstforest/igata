# 色の書き方

見本は `games/katamuki/Game/Palette.lean`。`palette` に色の役割を、`themes` に役割ごとの色を書く。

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
- 役割の抜けたテーマ、無い役割、表示名の無い役割とテーマは、エラーになる。
- 数で書いた色と、2色を混ぜた色は作れず、型エラーになる。`fade` と `posed` で透かすのはよい。
- 色は、Lospecなどで公開されているパレットから採り、テーマの名前をパレットの名前にする。見本は `games/bunnage/Game/Palette.lean`。
- 影や照りは、役割にするか、`ink.fade 0.4` のように透かした色を重ねる。

## ゲームの中で切り替える

`Theme` は規則の値で、色の数は持たない。`World` に置き、`renderIn` に渡す。

```lean
@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn w.kept.theme (drawWorld w)
```

| 書き方 | すること |
|---|---|
| `theme.next` | 次のテーマ。最後の次は最初 |
| `theme.label` | 表示名 |
| `Listed.all` | すべてのテーマ |

`Theme` は `Savable` なので、`saves` で選ぶ欄に入れれば残る。残した時のテーマが無くなっていたら、最初のテーマで始まる。

## 画面で色を直す

`dev` の「配色」で、ゲームの状態を変えずにテーマを見比べ、色を直す。「この色を保存」はLeanのファイルを書き換える。「足す」は、いま見えている色で新しいテーマを `themes` の最後に書く。
