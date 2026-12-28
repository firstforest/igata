# とりで

鉱石を集めて兵を作り、相手のとりでを落とす、リアルタイム戦略。

[どのゲームにもあるファイル](../../README.md#ゲームの読み方)のほかに、`Game/` には次があります。上から順に読みます。

| 場所 | 役目 |
|---|---|
| `Side.lean`、`Land.lean`、`Way.lean` | 陣営、地形、道探し |
| `Troop.lean` | 働き手と兵の状態と遷移 |
| `Hand.lean` | 選択と命令 |
| `Rival.lean` | 相手の考え |
| `Stage.lean` | 1ステップの中で受け渡す物 |
| `Decide.lean`、`Move.lean`、`Strike.lean`、`Settle.lean` | 決める、動く、当てる、受けて入れ替わる |
| `Paint.lean` | 戦場の絵 |
