# 定義ごとの反映の試作

`<作業場所>` は、このリポジトリの写し。ゲームのファイルを書き換えて戻すので、手元の物とは分ける。先に `<作業場所>` で `node igata.mjs check` を動かし、`IGATA_LEAN` にLeanの場所を入れる。

```
node gen.mjs <作業場所> 10 wide wide10             # むれを10個つないだ擬似ゲーム。最後に split を足すと、文字にする関数を区ごとに作る
node measure.mjs <作業場所> wide10 all             # 今の仕組みの時間
node proto.mjs <作業場所> wide10 all -O0 600       # 試作の時間と、変更後の指紋
node std.mjs <作業場所> wide10 all 600             # 全体を作り直した時の指紋
node ambient.mjs <作業場所>                       # 依存が名前に現れない変更を試すゲーム ambient
node proto.mjs <作業場所> ambient instance,macro,simp,name,variable,option,open,attr,reducible,notation,local -O0 60
node proto.mjs <作業場所> mure bench -O1 600 hot   # 差し替え口の重さ。plain で口なし
```

`gen.mjs` の `fat` は、ファイルを増やさず中身を厚くする。

`hits` は、`ambient` の `useX` のうち検査し直した物。`bad` は型エラーで、`simp`、`attr`、`reducible`、`option`、`open` では出るのが正しい。
