# 1ステップの書き方

見本は `games/mure/Game/`。

```lean
/-- 1ステップ -/
flow stepBattle : Action → Battle → Rand (Outcome × Array Cue) :=
  move → strike → suffer → turnOver → judge → signal
```

| 段 | すること | 渡す物 |
|---|---|---|
| `move` | 全員を動かし、着弾を集める | `Scene` |
| `strike` | 誰が何を受けるかを集める | `Blows` |
| `suffer` | 受けて、残る物と倒れる物に分ける | `Toll` |
| `turnOver` | 落とし物、湧き、参照の付け替え | `Settled` |
| `judge` | 続く、強化、負けを決める | `Outcome` |
| `signal` | 音や画面への合図を集める | `Array Cue` |

## 段を足す

```lean
/-- 受ける -/
stage suffer (s : @& Scene names) (blows : @& Blows names) : Toll names where
  …
```

- 段の名前と数は、ゲームが決める。
- `flow` が、引数の型を見て、前の段の出した物を渡す。前に出ていない物を受け取る段があると、エラーになる。
- 段ごとに違う型を出す。同じ型が2度出ると、順が決まらないのでエラーになる。
- どこでも使わない物を出す段、どの `flow` にも並べない段、`flow` を通さない呼び出しも、エラーになる。

中身を規則に分ける段は、本体を書かない。

```lean
/-- 当てる -/
stage strike (scene : Scene names) : Blows names
```

出す物の型に `Gathers` で、空の値、1つ足す計算、足す順で結果が変わらない証明を付ける。`assemble strike` が、それまでの規則をすべて動かす。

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

## 場に残る物を足す

`Props` に1欄足し、`move` で動かす。敵を指すなら、`Props.retarget` で付け替えないと型エラーになる。

## 種類をまたぐ規則を足す

1. `trait` を書き、`Victim` に加える。`has` に無い種類は型エラーになる。
2. `Hit` に欄を足し、`withstand` で効かせる。

種類ごとの違い(主人公の無敵など)は、`withstand` を呼ぶ前後に、その種類の側で書く。
