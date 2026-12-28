# 動きの確かめ方

型で防ぎきれない動きだけを、ゲームの `Test/` に書く。見本は `games/mure/Test/Rules.lean`。`dev` と `dist` には入らない。

```
mise igata test
mise igata test games/mure/replays/broken-3.json
```

## 筋書き

最初の状態、操作、成り立つことを書く。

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

つまみは初期値で動く。最初の状態も、`entry` と `transition` と公開された関数だけで作る。

## いつでも成り立つこと

`laws` に、1ステップの前と後の世界を比べて書く。筋書きの途中と、でたらめな操作のプレイ(`--plays` 回、1回 `--tick` ステップ)の全ステップで確かめる。種は毎回同じ順で使うので、結果はいつも同じになる。別の種は `--seed` で試す。

破れると、種ごとの操作とつまみを `replays/broken-種.json` に残す。直したら、その記録を `test` に渡して確かめる。`run`、`shot`、画面でも、同じつまみで開ける。

## エンジンとの約束

| 名前 | 型 |
|---|---|
| `Test.scenario` | `[Tuning] → UInt32 → String` |
| `Test.broken` | `[Tuning] → World → World → Array Cue → String` |

どちらも `Suite` に渡すだけでよい。
