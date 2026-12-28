# とりで

鉱石を集めて兵を作り、相手のとりでを落とすリアルタイムストラテジー。

[各ゲームに共通するファイル](../../README.md#ゲームの読み方)のほかに、`Game/` には次のファイルがあります。上から順に読むと理解しやすくなります。

| ファイル | 内容 |
|---|---|
| `Side.lean`、`Land.lean`、`Way.lean` | 陣営、地形、経路探索 |
| `Troop.lean` | 働き手と兵の状態と遷移 |
| `Hand.lean` | 兵の選択と命令 |
| `Rival.lean` | 対戦相手の思考 |
| `Stage.lean` | 1ステップの処理の間で受け渡すデータ |
| `Decide.lean`、`Move.lean`、`Strike.lean`、`Settle.lean` | 行動の決定、移動、攻撃の判定、ダメージの反映と兵の入れ替え |
| `Paint.lean` | 戦場の描画 |
| `Music.lean` | 曲 |
