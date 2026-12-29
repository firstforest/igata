# 良いBGMの基準

曲を作るときとレビューするときの基準。書き方は[曲の書き方](music.md)。「目安」は出典の無い、igata用の仮の値。

## 役割

- 曲ごとに、場面と、プレイヤーに伝えることを1文で決める。決まらない曲は作らない。
- どこにいるかは、最初の1、2小節で伝える([近藤浩治](https://www.nintendo.com/en-gb/Iwata-Asks/Iwata-Asks-Super-Mario-All-Stars/Vol-1-Super-Mario-History-Soundtrack-CD/3-Music-Follows-Function/3-Music-Follows-Function-219931.html))。伴奏だけの小節から始めない。
- 負けの曲と音は、責めずに「もう一度」と誘う(同上)。
- ゲームに入れ、遊びながら直す([近藤浩治](https://blog.goo.ne.jp/dekubar/e/a0d721a5ec1438f628d9b639edd48370))。

## 飽きにくさ

ループの秒数は `小節数 × steps × 15 ÷ 速さ`。同じ場面が続く時間をこれで割り、繰り返す回数を出す。

| 繰り返す回数 | 判断([出典](https://gamedeveloper.com/audio/rethinking-the-audio-loop-in-games)) |
|---|---|
| 2回まで | 許容できる |
| 3〜5回 | 多い |
| 6回以上 | 避ける |

回数が多いときは、次の順に試す。

1. 小節を増やし、後半を違う展開にする。FF7のフィールド曲は1周が4〜5分([植松伸夫](https://gamestalk.net/post-184314/))。
2. 場面の進み具合でレイヤーを増減する。増減のない時間が長ければ、旋律のレイヤーを休ませる時間を作る。
3. 旋律の音色を2小節ごとに替え、掛け合いにする([出典](https://qiita.com/tatmos/items/5e8a1dde70318e5f1c4c))。
4. 長く続く場面では、曲を止めて静かにする。

- 目立つ高音や決めの形ほど、繰り返しに早く気付かれる。1周に1回までにする(目安)。
- 最後の小節は、先頭の和音へ戻りたくなる形で終える。全パートを同時に休ませない(目安)。

## スケール

- 曲ごとに主音とスケールを1つ決め、その音で書く。使う音を絞ると、まとまりやすい([出典](https://qiita.com/tatmos/items/5e8a1dde70318e5f1c4c))。
- 雰囲気はスケールで選ぶ。明るい場面は長調、暗い場面は短調、不穏な場面はフリジアン(Eなら `e f g a b c d`)。
- スケールから外してよいのは、次の音だけ。

| 外す音 | 条件 | 例 |
|---|---|---|
| 主音へ戻る力を作る音 | 主音から数えて5度の和音の小節で使う。短調とドリアンでは主音の半音下、フリジアンでは主音の半音下と1音上 | Eマイナーの、Bの和音の `d#` |
| 借りた和音の音 | その小節の低音と和音が、同じ和音に揃う。旋律も、外した音の元の高さを鳴らさない | Dドリアンの、B♭の和音の `bb`。同じ小節で `b` は鳴らさない |
| 経過音 | 1拍より短く、拍の頭を避け、次に半音か全音隣の音へ進む | `d2 d#2` から次の小節の `e2` |

- 途中でスケールを変えるときは、フレーズの切れ目で、全パートを同時に変える(目安)。
- レイヤーと、同時に鳴る別の曲も、同じスケールにする。

## 旋律と伴奏

- 1フレーズは一息で歌える長さにし、間に休みを入れる([出典](https://qiita.com/tatmos/items/5e8a1dde70318e5f1c4c))。
- 隣の音への動きを基本にし、大きく跳ぶのは聞かせたい所だけにする。
- 同じリズムの形を繰り返し、音の高さか終わり方を変える。毎小節違う形にも、全小節同じ形にもしない(目安)。
- 拍の頭で長く伸ばす音は、その小節の和音の音にする。
- 旋律、和音、低音に役割を分け、主に使う音域をずらす。重なる所では、半音違いの音を同時に伸ばさない。
- 和音は速い分散和音か、低音の大きな跳躍で感じさせる([松前真奈美](https://www.nintendolife.com/features/mega-man-shovel-knight-and-save-me-mr-tako-composers-on-getting-that-retro-sound))。
- 薄い旋律は、少し遅らせて小さくした同じ旋律を重ねて厚くする(同上)。
- 太鼓は1、2小節の形を繰り返し、4小節か8小節の終わりだけ変える。低音は、低い太鼓と同じ拍に置く([出典](https://qiita.com/tatmos/items/5e8a1dde70318e5f1c4c))。

## 速さ

- 考える場面は遅く、反射で動く場面は速くする(目安)。
- 速いほど楽しくなるとは限らない。ジャンプアクションでも、80の曲は120の曲より、没入感と、操作できている感覚が高かった([60人の実験](https://www.uni-ulm.de/fileadmin/website_uni_ulm/iui.inst.100/institut/Papers/Prof_Rukzio/2019/p213-rogers.pdf))。
- 遊んでいる途中で速さを変えると、速くしても遅くしても、難しくなっていくと感じさせる。速くするほうが、遅くするより楽しいと評価された。成績の差は見つかっていない([32人の実験](https://www-live.dfki.de/fileadmin/user_upload/import/13472_Faster__harder__Investigating_the_Impact_of_Background_Music_Speed_on_Gameplay_Performance_and_Experience.pdf))。
- 途中で速くするのは、残り時間が少ないときなど、実際に状況が厳しくなる所だけにする(目安)。

## 状況に応じた変化

- レイヤーは、全部が同時に鳴る前提にせず、いろいろな組み合わせで鳴らせるように書く([出典](https://www.gamedeveloper.com/game-platforms/pure-vertical-layering-for-game-music-composers-from-spyder-to-sackboy-gdc-2021-))。`music` が返しうる組み合わせは、すべて曲として成り立たせる。
- 加わるレイヤーは、状況が変わったとはっきり分かる要素にする([出典](https://gamedeveloper.com/audio/adaptive-music-in-competitive-games))。
- 1つのレイヤーは1つの出来事だけを表し、他と違う音色か音域にする(目安)。
- 最初に鳴るレイヤーだけで、何の曲か分かるようにする。
- 加わったレイヤーは、次に書かれた音から鳴る。急いで伝えるレイヤーは、短い間隔で音を置く。
- 境目を行き来する条件では、入る条件と抜ける条件を分けるか、一定時間は続ける。戦いの曲を始めるまでの待ち時間を、見つかった敵の数と種類で0〜4秒に変え、敵が多ければすぐ始める例がある([Avatar: Frontiers of Pandora](https://www.audiokinetic.com/blog/music-system-for-avatar-frontiers-of-pandora))。続いている時間は `Effects` に持つ。
- 別の曲に替えると先頭からになる。すぐ戻る場面では、同じ曲の音量だけを変える。

## 効果音との住み分け

- 曲と `Hear` を並べて読み、遊びの判断に必要な効果音と、同じ音域、同じ波形で鳴り続けるレイヤーを無くす。
- 音程のある効果音(`arpeggio`)は、同時に鳴る曲の音階に合わせるか、音程の無い音にする([出典](https://comic.gamedev.net/forums/topic/650494-about-sfx-clashing-music))。`arpeggio` の `60` は `c4`。
- ぶつかるときは、曲の音数、特に低音を減らす(同上)。
- 危険を知らせる音は、曲が最も厚いときにも聞こえるようにする。
- スマートフォンでは200Hz(ほぼ `g3`)より下が弱く、100Hz(ほぼ `g2`)より下はほとんど鳴らない([出典](https://blog.landr.com/make-bass-audible-phone-speakers))。低音は倍音の多い `square` か `saw` にするか、1オクターブ上を薄く重ねる。

## 耳で確かめること

楽譜からは、心地よさと覚えやすさは分からない。長く流して聴き続けられなければ、曲のどこかが悪い([近藤浩治](https://www.siliconera.com/how-does-koji-kondo-make-his-tunes-catchy/))。

- 5分流しても、止めたくならない。
- 聴いた後に旋律を口ずさめる。
- 継ぎ目に気付かない。
- 曲が最も厚いときに、必要な効果音が聞こえる。
- スマートフォンでも低音の動きが分かる。
