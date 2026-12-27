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
- `palette` を書いたゲームでは、数で書いた色、`mix`、`tuning` の `color`、`render` が `check` と `dev` でエラーになる。
- `fade` と `posed` で透かすのはよい。
- 影や照りの色も役割にする。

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

`Theme` は `Savable` なので、`saves` で選ぶ欄に入れれば残る。残した時のテーマを消したゲームでは、残した物の全体を読めない。

## 画面で色を直す

`dev` の「配色」で、ゲームの状態を変えずにテーマを見比べ、色を直す。「この色を保存」はLeanのファイルを書き換える。「足す」は、いま見えている色で新しいテーマを `themes` の最後に書く。
