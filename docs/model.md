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

- `/-- … -/` は、図に出る名前です。無いとエラーになります。行き先が2つ以上ある遷移は、行き先ごとに、そこへ行く時の名前を書きます。
- 状態ごとに別の型になります。開いている間だけ残り時間があり、閉じた扉を時間で閉じることはできません。
- 状態の値は、同じファイルの中でも、書いた `entry` と `transition` からしか作れません。書いた行き先へ行かない遷移もエラーです。
- 出発する状態の欄を、読まず、行き先にも書かずに捨てるとエラーです。捨ててよい欄は、`transition deliver (h : Hauling) : Heading drops load := { ore := h.ore }` のように、行き先の後に並べます。どの欄も使わない遷移は、`(_d : Closed)` のように `_` で始まる名前で受け取ります。状態を丸ごと関数に渡すと、どの欄も使ったとみなします。
- どの状態からでも行ける遷移は、`transition halt (_d : Door) : Closed := {}` のように、出発する状態の代わりに `machine` の型を受け取ります。呼ぶ時は `door.halt` です。
- 行き先を `| gone` にすると、消えることを表します。

`Crowd` は、1体ずつ存在が保証された群れです。`Ref` で指した相手は必ず名簿にいて、`sift` で減らした後は、古い参照を `follow` で付け替えないと使えません。

### 状態からほかの駒を指す

`machine` に名簿を渡すと、状態の欄に `Ref` を書けます。相手が消えた時の片付け方を、欄ごとに `lost` で書きます。無いとエラーになります。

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

| 書き方 | 相手が消えると | 書ける欄 |
|---|---|---|
| `lost => 状態 { … }` | その状態へ移る。`{ … }` では、ほかの欄を名前で使える。欄の無い状態なら省ける | `Ref` |
| `lost => gone` | 自分も消える。`follow` の結果が `Option` になる | `Ref` |
| `lost => forget` | `Array` からは抜け、`Option` は `none` になる | `Array (Ref …)`、`Option (Ref …)` |

- 相手が2つとも消えた時は、上の欄から片付けます。移った先の状態でも、消えた相手の `lost` が続けて働きます。行き先が一回りする書き方はエラーです。
- 群れを減らした後は、`duty.follow alliesRemap foesRemap` で新しい名簿へ移します。移し忘れも、別の名簿で移すのも、型エラーです。
- `Ref` を包む自作の型は、`型名.follow` を書くと欄に使えます。相手が消えると続けられない型は、結果を `Option` にします。

## 種類をまたぐ性質の書き方

位置や残り時間、毒のように、いろいろな物が同じ形で持つ事柄は、`trait` で1か所に書きます。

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

- `has` に並べると、欄が付き、`barrel.fester` と書けるようになります。`machine` の状態にも `state Alive has Located, Venomed where` と書けます。
- 性質の操作は、その性質の欄しか見えず、触れません。毒の操作から体力は変えられません。
- `has` に書いていない物へ使うと、型エラーになります。
- 欄を好きな値にする関数は作られません。`machine` の状態を外から変えられるのは、遷移と、持たせた性質の操作だけです。
- 操作の結果に `Self` を書けるのは、`Self`、`Option Self`、`Self × 型` の形です。操作は同じ状態に留まるので、別の状態へ移るのは必ず `transition` です。

どのゲームでも使う `Located` と `Timed` は `Igata/Traits.lean`、このゲームの毒と凍結は `games/mure/Game/Traits.lean` にあります。

## 調整値の使い方

`tuning` に書いた値は、ファイルの頭に `variable [Tuning]` と書けば、名前だけで使えます。

```lean
variable [Tuning]

def Hero.steer (h : Hero) (dir : Vec2) : Hero :=
  h.moveBy (dir * h.slowed heroSpeed.val)
```

調整値を使う関数かは、`#check @Hero.steer` に `[Tuning]` が出るかで分かります。

## 図で見る

`model.md` と、`dev` の `/model.html` に出る。

- 規則の「与える物」は、`hit` に渡す値から読む。いつも同じ量なら数も出る。
- 前の段で作った物を渡すだけの規則には、読む物を作った関数ごとに出る。関数の `/-- … -/` が表示名になる。
- 渡す値をたどれない所は「読み取れない」と出る。

`/model.html` の「変更前と比べる」は、`main` から分かれた所と比べ、変わった所だけを色で示す。`mise igata diff` は、同じ差分に、消したり書き換えたりしたシナリオを添えて、PRに貼れるMarkdownで出す。変更前のゲームが、いまのエンジンで型の検査を通らない時は比べられない。
