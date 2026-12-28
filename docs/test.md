# テストの書き方

型で防ぎきれない問題だけを、ゲームの `Test/` に書く。見本は `games/mure/Test/Rules.lean`。`dev` と `dist` には入らない。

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

| 書き方 | すること |
|---|---|
| `wait n`、`hold [.walk .right] n`、`ui [.accept] n` | 何も押さず、ゲームの操作を、または画面の操作を押したまま、nステップ進める |
| `hold [.mouse, .grab] n (pointing := 場所)` | マウスをその場所に置いて、nステップ進める |
| `aim .select [場所, 場所]`、`click 場所` | 指す操作で押し、場所を1ステップずつたどって離す。画面の部品を押す |
| `waitFor "倒す" n fun world cues => …` | 1ステップ以上進め、起こるまで長くてnステップ待つ |
| `expect a < b` | 成り立つか確かめる。破れたら両辺の値が出る |

調整値は初期値で動く。最初の状態も、`entry` と `transition` と公開された関数だけで作る。

## 常に成り立つべき条件

`laws` に、1ステップの前と後の世界を比べて書く。シナリオの途中と、でたらめな操作のプレイ(`--plays` 回、1回 `--tick` ステップ)の全ステップで確かめる。種は毎回同じ順で使うので、結果はいつも同じになる。別の種は `--seed` で試す。

破れると、種ごとの操作と調整値を `replays/broken-種.json` に残す。直したら、その記録を `test` に渡して確かめる。`run`、`shot`、画面でも、同じ調整値で開ける。

## エンジンから使う定義

| 名前 | 型 |
|---|---|
| `Test.scenario` | `[Tuning] → UInt32 → String` |
| `Test.broken` | `[Tuning] → World → World → Array Cue → String` |

どちらも `Suite` に渡すだけでよい。
