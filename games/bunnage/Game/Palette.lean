import Igata
namespace Game
open Igata

/-- 色の役割 -/
palette where
  /-- 草原 -/
  grassland
  /-- 森 -/
  woodland
  /-- 村 -/
  villageGround
  /-- 荒れ地 -/
  wasteland
  /-- 竜の巣 -/
  nestGround
  /-- 崖 -/
  cliffTop
  /-- 崖の側面 -/
  cliffSide
  /-- 影と濃い文字 -/
  ink
  /-- 光と明るい札 -/
  paper
  /-- 目立つ光 -/
  sun
  /-- 体力と傷 -/
  berry
  /-- 攻撃の前ぶれ -/
  omen
  /-- スライムと経験値 -/
  sky
  /-- 炎 -/
  ember
  /-- 主人公とドラゴンの腹 -/
  amber
  /-- ドラゴンとたると屋根 -/
  crimson
  /-- ドラゴンの翼 -/
  crimsonShade
  /-- 石 -/
  stone
  /-- 石の光 -/
  stoneLight
  /-- 石の影 -/
  stoneShade
  /-- オークと木切れ -/
  wood
  /-- 幹とオークの腕 -/
  bark
  /-- 葉とゴブリン -/
  leaf
  /-- 葉の光 -/
  leafLight
  /-- 葉の影 -/
  leafShade
  /-- 小屋の壁 -/
  straw

/-- 配色 -/
themes Theme where
  /-- 昼 -/
  endesga32 where
    grassland := 0x63c74d
    woodland := 0x3e8948
    villageGround := 0xead4aa
    wasteland := 0xe4a672
    nestGround := 0x68386c
    cliffTop := 0xc28569
    cliffSide := 0x733e39
    ink := 0x3e2731
    paper := 0xffffff
    sun := 0xfee761
    berry := 0xff0044
    omen := 0xff0044
    sky := 0x0099db
    ember := 0xf77622
    amber := 0xfeae34
    crimson := 0xe43b44
    crimsonShade := 0xa22633
    stone := 0x8b9bb4
    stoneLight := 0xc0cbdc
    stoneShade := 0x5a6988
    wood := 0xb86f50
    bark := 0x733e39
    leaf := 0x265c42
    leafLight := 0x3e8948
    leafShade := 0x193c3e
    straw := 0xe8b796
  /-- 夕暮れ -/
  resurrect64 where
    grassland := 0xa2a947
    woodland := 0x676633
    villageGround := 0xe6904e
    wasteland := 0xcd683d
    nestGround := 0x6b3e75
    cliffTop := 0x9e4539
    cliffSide := 0x6e2727
    ink := 0x2e222f
    paper := 0xffffff
    sun := 0xf9c22b
    berry := 0xc32454
    omen := 0xfbff86
    sky := 0x4d9be6
    ember := 0xfb6b1d
    amber := 0xfbb954
    crimson := 0xe83b3b
    crimsonShade := 0xae2334
    stone := 0x9babb2
    stoneLight := 0xc7dcd0
    stoneShade := 0x625565
    wood := 0x966c6c
    bark := 0x4c3e24
    leaf := 0x239063
    leafLight := 0x1ebc73
    leafShade := 0x165a4c
    straw := 0xfca790
  /-- 夜 -/
  sweetie16 where
    grassland := 0x257179
    woodland := 0x29366f
    villageGround := 0x566c86
    wasteland := 0x333c57
    nestGround := 0x5d275d
    cliffTop := 0x1a1c2c
    cliffSide := 0x3b5dc9
    ink := 0x1a1c2c
    paper := 0xf4f4f4
    sun := 0xffcd75
    berry := 0xb13e53
    omen := 0xffcd75
    sky := 0x41a6f6
    ember := 0xef7d57
    amber := 0xffcd75
    crimson := 0xb13e53
    crimsonShade := 0xef7d57
    stone := 0x94b0c2
    stoneLight := 0xf4f4f4
    stoneShade := 0x3b5dc9
    wood := 0xef7d57
    bark := 0xb13e53
    leaf := 0x38b764
    leafLight := 0xa7f070
    leafShade := 0x1a1c2c
    straw := 0xffcd75
end Game
