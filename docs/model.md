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
  /-- 時がたつ -/
  transition tick (d : Open) : Open | Closed :=
    match d.left.pred? with
    | some left => .open { left }
    | none => .closed {}
```

- `/-- … -/` は、図に出る名前です。無いとエラーになります。
- 状態ごとに別の型になります。開いている間だけ残り時間があり、閉じた扉を時間で閉じることはできません。
- 状態の値は、同じファイルの中でも、書いた `entry` と `transition` からしか作れません。書いた行き先へ行かない遷移もエラーです。
- 行き先を `| gone` にすると、消えることを表します。

`Crowd` は、1体ずつ存在が保証された群れです。`Ref` で指した相手は必ず名簿にいて、`sift` で減らした後は、古い参照を `follow` で付け替えないと使えません。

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

## つまみの使い方

`tuning` に書いた値は、ファイルの頭に `variable [Tuning]` と書けば、名前だけで使えます。

```lean
variable [Tuning]

def Hero.steer (h : Hero) (dir : Vec2) : Hero :=
  h.moveBy (dir * h.slowed heroSpeed.val)
```

つまみを使う関数かは、`#check @Hero.steer` に `[Tuning]` が出るかで分かります。

## 図で見る

`model.md` と、`dev` の `/model.html` に出る。

- 規則の「与える物」は、`hit` に渡す値から読む。いつも同じ量なら数も出る。
- 前の段で作った物を渡すだけの規則には、読む物を作った関数ごとに出る。関数の `/-- … -/` が表示名になる。
- 渡す値をたどれない所は「読み取れない」と出る。

`/model.html` の「変更前と比べる」は、`main` から分かれた所と比べ、変わった所だけを色で示す。`mise igata diff` は、同じ差分をPRに貼れるMarkdownで出す。変更前のゲームが、いまのエンジンで型の検査を通らない時は比べられない。
