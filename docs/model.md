# モデルの書き方

## 状態と遷移の書き方

```lean
/-- 扉 -/
machine Door where
  /-- 閉 -/
  state Closed
  /-- 開 -/
  state Open where
    /-- 閉まるまで -/
    left : Pos
  /-- 置く -/
  entry place : Closed := {}
  /-- 開ける -/
  transition push (_d : Closed) : Open := { left := 60 }
  transition tick (d : Open) : /-- 開いている -/ Open | /-- ひとりでに閉まる -/ Closed :=
    match d.left.pred? with
    | some left => .open { left }
    | none => .closed {}
```

- `/-- … -/` は、図に出る名前です。書かないとエラーになります。行き先が2つ以上ある遷移は、行き先ごとに名前を書きます。
- 状態ごとに別の型になります。残り時間は開いている間だけあり、閉じた扉を時間で閉じることはできません。
- 状態の値は、同じファイルの中でも、書いた `entry` と `transition` からしか作れません。書いた行き先へ行かない遷移もエラーです。
- 出発する状態のフィールドを、読まず、行き先にも書かずに捨てるとエラーです。捨ててよいフィールドは、`transition deliver (h : Hauling) : Heading drops load := { ore := h.ore }` のように、行き先の後に並べます。どのフィールドも使わない遷移は、`(_d : Closed)` のように `_` で始まる名前で受け取ります。状態全体を関数に渡すと、どのフィールドも使ったとみなします。
- どの状態からでも行ける遷移は、`transition halt (_d : Door) : Closed := {}` のように、出発する状態の代わりに `machine` の型を受け取ります。呼ぶときは `door.halt` です。
- 行き先を `| gone` にすると、消えることを表します。

`Crowd` は、個体の集まりを表す型です。`Ref` が指す相手は、必ず名簿に存在します。`sift` で個体を減らした後は、古い参照を `follow` で更新しないと使えません。

### 状態からほかの個体を参照する

`machine` に名簿を渡すと、状態のフィールドに `Ref` を書けます。相手が消えたときの処理は、フィールドごとに `lost` で書きます。書かないとエラーになります。

```lean
/-- 護衛 -/
machine Duty (allies foes : Array Nat) where
  /-- 守る -/
  state Guard
  /-- 追う -/
  state Chase where
    /-- 狙う敵 -/
    target : Ref foes, lost => Guard
  /-- かばう -/
  state Cover where
    /-- 守る相手 -/
    ward : Ref allies, lost => Chase { target }
    /-- 狙う敵 -/
    target : Ref foes, lost => Guard
    /-- 当たった相手 -/
    struck : Array (Ref foes), lost => forget
  /-- 立つ -/
  entry stand : Guard := {}
```

| 書き方 | 相手が消えると | 書けるフィールド |
|---|---|---|
| `lost => 状態 { … }` | その状態へ移る。`{ … }` では、ほかのフィールドを名前で使える。フィールドのない状態なら省ける | `Ref` |
| `lost => gone` | 自分も消える。`follow` の結果が `Option` になる | `Ref` |
| `lost => forget` | `Array` からは抜け、`Option` は `none` になる | `Array (Ref …)`、`Option (Ref …)` |

- 相手が2つとも消えたときは、上のフィールドから順に処理します。移った先の状態でも、消えた相手の `lost` が続けて適用されます。行き先が循環する書き方はエラーです。
- 群れを減らした後は、`duty.follow alliesRemap foesRemap` で新しい名簿へ移します。移し忘れも、別の名簿で移すのも、型エラーです。
- `Ref` を包む自作の型は、`型名.follow` を定義するとフィールドに使えます。相手が消えると値を保てない型は、結果を `Option` にします。

## 種類をまたぐ性質の書き方

位置や残り時間、毒のように、さまざまなものに共通するデータは、`trait` で1か所にまとめて書きます。

```lean
/-- 毒を受ける -/
trait Venomed where
  /-- 毒の残り -/
  venom : Option Pos
  /-- 毒を1ステップ進める -/
  action fester (s : Self) : Self := { venom := s.venom.bind (·.pred?) }

/-- 樽 -/
structure Barrel has Located, Venomed where
  /-- 中身 -/
  amount : Nat

def stagger [Located α] [Venomed α] (a : α) : α := Located.moveBy (Venomed.fester a) ⟨1, 0⟩
```

- `has` に並べると、フィールドが追加され、`barrel.fester` と書けるようになります。`machine` の状態にも `state Alive has Located, Venomed where` と書けます。
- 性質の操作は、その性質のフィールドしか読み書きできません。毒の操作から体力は変えられません。
- `has` に書いていないものに使うと、型エラーになります。
- フィールドに任意の値を設定する関数は生成されません。`machine` の状態を外から変えられるのは、遷移と、その状態が持つ性質の操作だけです。
- 操作の結果に `Self` を書けるのは、`Self`、`Option Self`、`Self × 型` の形です。操作は同じ状態に留まるので、別の状態へ移るのは必ず `transition` です。

どのゲームでも使う `Located` と `Timed` は `Igata/Traits.lean`、「むれ」の毒と凍結は `games/mure/Game/Traits.lean` にあります。

## 調整値の使い方

`tuning` に書いた値は、ファイルの先頭に `variable [Tuning]` と書けば、名前だけで使えます。

```lean
variable [Tuning]

def Hero.steer (h : Hero) (dir : Vec2) : Hero :=
  h.moveBy (dir * h.slowed heroSpeed.val)
```

関数が調整値を使うかどうかは、`#check @Hero.steer` に `[Tuning]` が出るかで分かります。

## 図で見る

図は、`model.md` と、`dev` で起動中の `/model.html` に表示されます。

- 規則の「与える物」は、`hit` に渡す値から読み取ります。常に同じ量なら、数値も表示します。
- 前の段で作った値を渡すだけの規則は、その値を作った関数ごとに表示します。関数の `/-- … -/` が表示名になります。
- 渡す値を特定できない場合は「読み取れない」と表示します。

`/model.html` の「変更前と比べる」を押すと、`main` から分岐した時点と比較し、変わった部分だけを色分けして表示します。`mise igata diff` は、同じ差分と、削除または変更したテストシナリオを、PRに貼れるMarkdownで出力します。変更前のゲームが現在のエンジンで型の検査を通らない場合は、比較できません。
