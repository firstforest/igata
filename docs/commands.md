# 命令

`--game 名前` でゲームを選びます。`check`、`diff`、`test` は、省くとすべてのゲームを確かめます。ゲームの中の記録を渡す時も省けます。

| 命令 | すること |
|---|---|
| `mise igata dev` | 手元で動かす |
| `mise igata check` | 型と境目を検査し、図を作り直す |
| `mise igata diff` | 図と筋書きの、`main` から分かれた後の変更を、PRに貼れるMarkdownで出す。`--since` で相手を変える |
| `mise igata test` | 筋書きと、いつでも成り立つことを、画面なしで確かめる |
| `mise igata run 記録.json --tick 600` | 画面なしで進め、状態を文字で出す |
| `mise igata shot 記録.json --tick 600 --out 絵.png` | その時点の画像を作る |
| `mise igata video 記録.json --tick 600 --seconds 5 --out 動画.mp4` | その時点までの5秒を、音の付いた動画にする。`--seconds` を省くと始めから |
| `mise igata page "tap enter; hold right 60; film 3 10"` | 実際の画面を裏で操作し、撮る |
| `mise igata same 記録.json` | 再生が完全に一致するか確かめる |
| `mise igata bench --game mure --set maxFoes=10000,spawnCount=200,spawnEvery=1` | 計算時間を測る |
| `mise igata reload` | 反映が、変えた所だけの検査で済むか確かめる |
| `mise igata dist` | 公開できる形を `dist/` に作る |

記録は、画面の「記録を保存」で、ゲームの `replays/` に入ります。省くと、`--hold` の操作を押し続けます。

動画は、記録を再生し直して作る、1280×720、毎秒60枚のmp4です。`dev` の画面の「動画を保存」でも、いま映っている所までを動画にできます。遊んでいる途中でつまみやコードを変えた時は、控えのある所(直近の1分は1秒ごと、それより前は10秒ごと)から、いまの値とコードで進め直した絵になります。

`page` は、画面なしのEdgeかChromeで開発用の画面を開きます。つまみ、エラー表示、モデルの図(`open /model.html`、変更前との差分は `open /model.html?since=main`)も撮れます。書ける操作は `mise igata` で出ます。

- 絵は `.igata/page/` に入り、次に動かすと消えます。残すなら `--out` で場所を変えます。
- ブラウザのエラーと、コンソールへの出力も出します。エラーがあれば失敗で終わります。
- 時計を止めて1ステップずつ進めるので、同じ操作なら同じ絵になり、画面の計算時間は0のままです。
