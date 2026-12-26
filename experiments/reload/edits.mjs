import fs from 'node:fs';import path from 'node:path';
export const edits={
 look:['見た目の文字',[['Look','"ちからつきた"','"おわり"']]],
 body:['関数の中身(Settle)',[['Settle','(1.0)#','']]],
};
const rep=(f,a,b)=>[f,a,b];
Object.assign(edits,{
 body:['規則の中身 Settle',[rep('Settle','if d < 18 then','if d < 60 then')]],
 foe:['敵の遷移の中身 Enemy',[rep('Enemy','dist e.pos hero < 230','dist e.pos hero < 250')]],
 trait:['traitのactionの中身',[rep('Traits','then some 45','then some 50')]],
 arg:['引数を足す 3ファイル',[rep('Strike','def waveReach (s : @& Scene names)','def waveReach (s : @& Scene names) (more : Float)'),rep('Strike','some (80 +','some (more + 80 +'),rep('Strike','match waveReach s with','match waveReach s 0 with'),rep('Settle','(waveReach s)','(waveReach s 0)'),rep('Step','(waveReach s)','(waveReach s 0)')]],
 field:['状態に欄を足す Battle',[rep('Move','cooldown, kills } =>','cooldown, kills, extra := _ } =>'),rep('World','  /-- 倒した数 -/\n  kills : Nat\n','  /-- 倒した数 -/\n  kills : Nat\n  /-- 足した欄 -/\n  extra : Nat := 0\n')]],
 hit:['traitの使う型に欄を足す Hit',[rep('Traits','  chill : Bool := false\n','  chill : Bool := false\n  /-- 足した欄 -/\n  extra : Nat := 0\n')]],
 shared:['共有の値 poolRadius',[rep('World','poolRadius : Float := 48','poolRadius : Float := 60')]],
 knob:['つまみを足す',[rep('Tuning','  /-- 敵の色 -/','  /-- 足した -/\n  extra : 0 .. 1 := 0.5\n  /-- 敵の色 -/')]],
});

if(process.argv[3]==='mure3')Object.assign(edits,{limit:['',[rep('World','limit : Nat := 8','limit : Nat := 5')]],grow:['',[rep('World','limit : Nat := 8','limit : Nat := 9')]],twice:['',[rep('World','n * 2','n * 3')]],same:['',[rep('World','n * 2','2 * n')]]});
if(process.argv[3]==='ambient')Object.assign(edits,{instance:['',[rep('World','def rankLater','instance rankLater')]],macro:['',[rep('World','`(7)','`(8)')]],simp:['',[rep('World','@[simp] theorem twice_eq','theorem twice_eq')]],name:['',[rep('World','def unusedName','def magic')]],variable:['',[rep('Stage','variable (spare : Nat)','variable (spare : Int)')]],option:['',[rep('Stage','autoImplicit true','autoImplicit false')]]});
export function apply(G,k){const save=new Map();for(const[f,a,b]of edits[k][1]){const F=path.join(G,f+'.lean');let x=fs.readFileSync(F,'utf8');if(!save.has(F))save.set(F,x);const i=x.lastIndexOf(a);if(i<0)throw Error(k+f+a);x=x.slice(0,i)+b+x.slice(i+a.length);fs.writeFileSync(F,x);}return()=>{for(const[F,x]of save)fs.writeFileSync(F,x);}}
