import fs from 'node:fs';import path from 'node:path';
const games=path.join(process.argv[2],'games'),game=path.join(games,'ambient');
fs.rmSync(game,{recursive:true,force:true});fs.cpSync(path.join(games,'mure'),game,{recursive:true});
const insert=(file,before,text)=>{const at=path.join(game,'Game',file),old=fs.readFileSync(at,'utf8');if(!old.includes(before))throw Error(file+' '+before);fs.writeFileSync(at,old.replace(before,()=>text+before));};
insert('World.lean','def poolRadius',String.raw`class Rank (α : Type) where rank : Nat
instance rankFirst : Rank Nat := ⟨1⟩
def rankLater : Rank Nat := ⟨2⟩
macro "seven" : term => ${"`"}(7)
def twice (n : Nat) : Nat := n * 2
@[simp] theorem twice_eq (n : Nat) : twice n = n * 2 := rfl
def _root_.Igata.magic : Nat := 3
namespace Hidden
def deep : Nat := 5
end Hidden
def thrice (n : Nat) : Nat := n * 3
theorem thrice_eq (n : Nat) : thrice n = n * 3 := rfl
attribute [simp] thrice_eq
@[reducible] def Alias : Type := Nat
notation "eight" => 8
def unusedName : Nat := 4
`);
insert('Stage.lean','abbrev Attack',String.raw`open Hidden
def useOpen : Nat := deep
theorem useAttr (n : Nat) : thrice n = n * 3 := by simp
def useAlias : Alias := (inferInstance : Inhabited Alias).default
def useNotation : Nat := eight
section
local instance rankLocal : Rank Nat := ⟨9⟩
def useLocal : Nat := Rank.rank Nat
end
def useRank : Nat := Rank.rank Nat
def useSeven : Nat := seven
theorem useSimp (n : Nat) : twice n = n * 2 := by simp
def useMagic : Nat := magic
section
variable (spare : Nat)
def useSpare := spare
set_option autoImplicit true
def useOption (x : Fin k) : Nat := x.val
end
`);
