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
  /-- 草の葉 -/
  tuft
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
  /-- 経験値と残り時間 -/
  sky
  /-- 炎 -/
  ember
  /-- 主人公 -/
  heroSkin
  /-- スライム -/
  slimeSkin
  /-- ゴブリン -/
  goblinSkin
  /-- オーク -/
  orcSkin
  /-- オークの腕 -/
  orcShade
  /-- ゴーレム -/
  golemSkin
  /-- ゴーレムの腕 -/
  golemShade
  /-- ドラゴン -/
  dragonSkin
  /-- ドラゴンの翼 -/
  dragonShade
  /-- ドラゴンの腹 -/
  dragonBelly
  /-- 小石 -/
  pebble
  /-- 小石の光 -/
  pebbleLight
  /-- 岩 -/
  rock
  /-- 岩の光 -/
  rockLight
  /-- 大岩 -/
  boulder
  /-- 大岩の光 -/
  boulderLight
  /-- 大岩のひび -/
  boulderCrack
  /-- 枝と木切れ -/
  wood
  /-- 幹 -/
  bark
  /-- 腰布 -/
  cloth
  /-- 枝の葉 -/
  leaf
  /-- 木の陰の葉 -/
  treeShade
  /-- 木の葉 -/
  treeLeaf
  /-- 木の光る葉 -/
  treeLight
  /-- たる -/
  barrel
  /-- たるの輪 -/
  hoop
  /-- 小屋の壁 -/
  wall
  /-- 小屋の戸 -/
  door
  /-- 小屋の屋根 -/
  roof
  /-- 塔 -/
  tower
  /-- 塔のれんが -/
  towerBrick
  /-- 塔の窓 -/
  towerWindow

/-- 配色 -/
themes Theme where
  /-- 昼 -/
  noon where
    grassland := 0x8ecf6b
    woodland := 0x6ab05e
    villageGround := 0xbbd17b
    wasteland := 0xc6b26c
    nestGround := 0x7f6f75
    tuft := 0x3f6f48
    cliffTop := 0xb08a63
    cliffSide := 0x8d6d52
    ink := 0x3b2a2a
    paper := 0xfffaf0
    sun := 0xffd24a
    berry := 0xe4536a
    sky := 0x4aa3df
    ember := 0xff8c2e
    heroSkin := 0xffb347
    slimeSkin := 0x5cc8e8
    goblinSkin := 0x5fae4e
    orcSkin := 0xa0785a
    orcShade := 0x7d5d49
    golemSkin := 0x8d99a6
    golemShade := 0x70727b
    dragonSkin := 0xd8483e
    dragonShade := 0xa13e37
    dragonBelly := 0xf2a65a
    pebble := 0x9aa3ab
    pebbleLight := 0xc9d0d6
    rock := 0x88919a
    rockLight := 0xa9b2ba
    boulder := 0x6f7780
    boulderLight := 0x8d969f
    boulderCrack := 0x565d65
    wood := 0x8a5a34
    bark := 0x7a4e2d
    cloth := 0x7a4a2b
    leaf := 0x4f9e46
    treeShade := 0x3f8f48
    treeLeaf := 0x55a854
    treeLight := 0x7cc46c
    barrel := 0xb5402f
    hoop := 0x5b4a42
    wall := 0xe3c598
    door := 0x6b4226
    roof := 0xc0563f
    tower := 0xb9b2a5
    towerBrick := 0x9d968a
    towerWindow := 0x4b4a52
end Game
