# 1ステップの処理の書き方

1ステップの処理は、「段」と呼ぶ関数を順につないで作る。

実装例は `games/mure/Game/`。

```lean
/-- 1ステップ -/
flow stepBattle : Action → Battle → Rand (Outcome × Array Cue) :=
  move → strike → suffer → turnOver → judge → signal
```

| 段 | 内容 | 次に渡すデータ |
|---|---|---|
| `move` | 全員を動かし、着弾を集める | `Scene` |
| `strike` | 誰が何を受けるかを集計する | `Blows` |
| `suffer` | ダメージなどを反映し、残るものと倒れるものに分ける | `Toll` |
| `turnOver` | 落とし物、敵の出現、参照の更新 | `Settled` |
| `judge` | 続行、強化の選択、敗北のどれになるかを決める | `Outcome` |
| `signal` | 音や画面への合図を集める | `Array Cue` |

## 段を追加する

```lean
/-- 受ける -/
stage suffer (s : @& Scene names) (blows : @& Blows names) : Toll names where
  …
```

- 段の名前と数は、ゲームごとに自由に決められる。
- `flow` が、引数の型をもとに、前の段の結果を渡す。前の段の結果にない型を受け取る段があると、エラーになる。
- 段ごとに異なる型を返す。同じ型を返す段が2つあると、順序が決まらないのでエラーになる。
- 結果が使われない段、どの `flow` にも並んでいない段、`flow` を通さない段の呼び出しも、エラーになる。

処理を複数の規則に分ける段では、本体を書かない。

```lean
/-- 当てる -/
stage strike (scene : Scene names) : Blows names
```

返す型には `Gathers` のインスタンスを定義し、空の値、1つ追加する計算、追加する順序で結果が変わらないことの証明を書く。`assemble strike` は、それより前に書いた規則をすべて実行する。

## 攻撃や効果を追加する

`assemble strike` より前に、`system` を1つ追加する。

```lean
/-- 毒の沼 -/
system pools in strike reads props.pools, everyone := do
  for pool in pools do
    for target in everyone.within poolRadius pool.pos do
      hit target { venom := 20 }
```

- `reads` には、`Scene` のフィールドか、`Scene.名前` の関数を書く。本体では、`.` の後の名前で使える。書いていないフィールドを読んでも、書いたフィールドを読まなくても、型エラーになる。
- 近くのものは `for … in ….within 半径 中心` で繰り返す。敵だけなら `foesBeforeMove`、主人公も含むなら `everyone`。
- `hit` で影響を与えることはできるが、途中の合計は読めない。
- 規則を並べる順序で結果は変わらない。`Hit` にフィールドを追加したら、`join_comm` と `join_assoc` の証明も直す。証明が通らないと `Gathers` が型エラーになる。小数の足し算は順序で結果が変わるので、`Nudge` のような整数を使う。
- 倒れたことで新たに攻撃が起きるもの(爆弾など)は、`Props` に置いて後のステップで判定する。

## 場に残るものを追加する

`Props` にフィールドを1つ追加し、`move` で動かす。敵を参照するなら、`Props.retarget` で参照を更新しないと型エラーになる。

## 複数の種類に共通する規則を追加する

1. `trait` を書き、`Victim` に加える。`has` にない種類は型エラーになる。
2. `Hit` にフィールドを追加し、`withstand` で効果を反映する。

種類ごとの違い(主人公の無敵など)は、`withstand` を呼ぶ前後に、その種類の側に書く。
