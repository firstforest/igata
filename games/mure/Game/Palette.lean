import Igata
namespace Game
open Igata

/-- 色の役割 -/
palette where
  /-- 地面 -/
  ground
  /-- 地面の点 -/
  speck
  /-- 影と目 -/
  ink
  /-- 文字と光 -/
  paper
  /-- 目立つ文字と弾 -/
  gold
  /-- 主人公と経験値 -/
  mint
  /-- 体力と傷 -/
  rose
  /-- 凍結と雷 -/
  ice
  /-- 毒 -/
  toxic
  /-- 炎 -/
  flame
  /-- ふつうの敵 -/
  berry
  /-- すばやい敵 -/
  amber
  /-- 突進する敵 -/
  crimson
  /-- 突進の前ぶれ -/
  alarm
  /-- 突進 -/
  flare
  /-- 突進の後の休み -/
  dusk
  /-- 毒を吐く敵 -/
  moss
  /-- 爆弾 -/
  slate
  /-- 札 -/
  panel
  /-- 選択中の札 -/
  lit

/-- 配色 -/
themes Theme where
  /-- 夜 -/
  night where
    ground := 0x141c2f
    speck := 0x2a3654
    ink := 0x0d1321
    paper := 0xf4f1e8
    gold := 0xffd166
    mint := 0x5eead4
    rose := 0xff6b81
    ice := 0x9bdcff
    toxic := 0x9be564
    flame := 0xff7b00
    berry := 0xb5446e
    amber := 0xff9f1c
    crimson := 0xa4243b
    alarm := 0xd7263d
    flare := 0xff3b3b
    dusk := 0x7b3b52
    moss := 0x6a994e
    slate := 0x3d405b
    panel := 0x24304f
    lit := 0x34466f
end Game
