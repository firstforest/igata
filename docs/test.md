# テストの書き方

型で防ぎきれない問題だけを、ゲームの `Test/` に書く。実装例は `games/mure/Test/Rules.lean`。`dev` と `dist` には入らない。

```
mise igata test
mise igata test games/mure/replays/broken-3.json
```

## テストシナリオ

最初の状態、操作、期待する結果を書く。

```lean
{ name := "毒の沼に入ると、主人公の体力が減る"
  start := arena (pools := #[{ pos := .zero, left := 300 }])
  script := do
    wait 60
    expect (← battle).hero.health.now.val < 12 }
```

| 書き方 | 内容 |
|---|---|
| `wait n`、`hold [.walk .right] n`、`ui [.accept] n` | 左から順に、何も押さずに、ゲームの操作を押したまま、UIの操作を押したまま、nステップ進める |
| `hold [.mouse, .grab] n (pointing := 場所)` | マウスをその場所に置いて、nステップ進める |
| `aim .select [場所, 場所]`、`click 場所` | `aim` は、押したまま指定した場所を1ステップずつ移動して離す。`click` は、UIの部品を押す |
| `waitFor "倒す" n fun world cues => …` | 条件を満たすまで、1ステップ以上、最大nステップ進める |
| `expect a < b` | 条件が成り立つか確認する。成り立たなければ、両辺の値を表示する |

調整値は初期値を使う。最初の状態は、`entry` と `transition` と公開された関数だけで作る。

## 常に成り立つべき条件

`laws` に、1ステップの前後の世界を比較する条件を書く。シナリオの途中と、ランダムな操作によるプレイ(`--plays` 回、1回 `--tick` ステップ)の全ステップで確認する。シードは毎回同じ順で使うので、結果は常に同じになる。別のシードは `--seed` で試す。

条件が成り立たなかった場合は、操作と調整値を `replays/broken-シード.json` に保存する。修正したら、その記録を `test` に渡して確認する。`run`、`shot`、画面でも、同じ調整値で開ける。

## エンジンから使う定義

| 名前 | 型 |
|---|---|
| `Test.scenario` | `[Tuning] → UInt32 → String` |
| `Test.broken` | `[Tuning] → World → World → Array Cue → String` |

どちらも `Suite` を使って定義する。
