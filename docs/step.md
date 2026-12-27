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

`Source` に1つ足し、`all` と `Source.attack` に書く。漏れは型エラーになる。

```lean
| .pools => fun s ledger =>
  s.props.pools.foldl (init := ledger) fun ledger pool =>
    s.everyoneNear pool.pos poolRadius ledger fun l target _ => l.hit target { venom := 20 }
```

- 書き足せるだけで、途中の合計は読めない。
- 並べる順で結果を変えない。`Hit` に欄を足したら、`join_comm` と `join_assoc` を通す。無いと `gather` が型エラーになる。小数の和は通らないので、`Nudge` のような整数を使う。
- 倒れた結果でまた当てる物(爆弾)は、`Props` に置いて後のステップで当てる。

## 場に残る物を足す

`Props` に1欄足し、`move` で動かす。敵を指すなら、`Props.retarget` で付け替えないと型エラーになる。

## 種類をまたぐ規則を足す

1. `trait` を書き、`Victim` に加える。`has` に無い種類は型エラーになる。
2. `Hit` に欄を足し、`withstand` で効かせる。

種類ごとの違い(主人公の無敵など)は、`withstand` を呼ぶ前後に、その種類の側で書く。
