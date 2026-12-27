# 1ステップの書き方

見本は `games/mure/Game/`。

| 段 | すること | 渡す物 |
|---|---|---|
| `move` | 全員を動かし、着弾を集める | `Scene` |
| `strike` | 誰が何を受けるかを集める | `Blows` |
| `suffer` | 受けて、残る物と倒れる物に分ける | `Toll` |
| `turnOver` | 落とし物、湧き、参照の付け替え | `Battle` |
| `judge` | 続く、強化、負けを決める | `Outcome` |

## 当てる物を足す

`assemble strike` より前に、`system` を1つ足す。

```lean
/-- 毒の沼 -/
system pools in strike reads props.pools, everyone := do
  for pool in pools do
    for target in everyone.within poolRadius pool.pos do
      hit target { venom := 20 }
```

- `reads` には、`Scene` の欄か、`Scene.名前` の関数を書く。最後の名前で使える。書いていない欄を読む、書いて読まない、のどちらも型エラーになる。
- 近くの物は `for … in ….within 半径 中心` で回す。敵だけなら `foesBeforeMove`、主人公も含むなら `everyone`。
- `hit` で出せるだけで、途中の合計は読めない。
- 並べる順で結果は変わらない。`Hit` に欄を足したら、`join_comm` と `join_assoc` を通す。無いと `Gathers` が型エラーになる。小数の和は通らないので、`Nudge` のような整数を使う。
- 倒れた結果でまた当てる物(爆弾)は、`Props` に置いて後のステップで当てる。

## 段を足す

```lean
stage strike : Scene names → Blows names
```

`Gathers` で、出す物の型に、空の値、1つ足す計算、足す順で結果が変わらない証明を付ける。`assemble strike` が、それまでの規則をすべて動かす関数 `strike` を作る。

## 場に残る物を足す

`Props` に1欄足し、`move` で動かす。敵を指すなら、`Props.retarget` で付け替えないと型エラーになる。

## 種類をまたぐ規則を足す

1. `trait` を書き、`Victim` に加える。`has` に無い種類は型エラーになる。
2. `Hit` に欄を足し、`withstand` で効かせる。

種類ごとの違い(主人公の無敵など)は、`withstand` を呼ぶ前後に、その種類の側で書く。
