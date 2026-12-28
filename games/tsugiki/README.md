# つぎき

スキルツリーを継ぎ木して育て、ランの中で自動で咲かせるローグライト。

[どのゲームにもあるファイル](../../README.md#ゲームの読み方)のほかに、`Game/` には次があります。上から順に読みます。

| 場所 | 役目 |
|---|---|
| `Part.lean` | 部品。効果と解放条件 |
| `Tree.lean` | 木と手持ち。継ぐ、抜く |
| `Canopy.lean` | ランの中の木。解放の進み方と、効果の合計 |
| `Traits.lean`、`Enemy.lean`、`Hero.lean` | 性質、敵と主人公 |
| `Stage.lean` | 1ステップの中で受け渡す物 |
| `Move.lean`、`Strike.lean`、`Settle.lean` | 動く、当てる、受けて入れ替わる |
| `Paint.lean` | 部品と木の絵 |
