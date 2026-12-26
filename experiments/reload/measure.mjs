import fs from 'node:fs';import path from 'node:path';
const [,,lab,game,only,settleOpt]=process.argv;
const {Project}=await import(path.join(lab,'tools/dev.mjs'));const {Runtime,Session,tuningValues}=await import(path.join(lab,'host/core.js'));
const G=path.join(lab,'games',game,'Game');
const edits={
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
const p=new Project(game),t=performance.now(),r0=await p.start(()=>{});if(!r0.ok){console.log(JSON.stringify(r0.notes).slice(0,1500));process.exit(1)}
console.error(game,'起動',((performance.now()-t)/1e3).toFixed(1));
if(settleOpt!=='nosettle'){await p.refine();}
const rt=await Runtime.load(fs.readFileSync(path.join(lab,'runtime/rt.wasm'))),s=new Session(rt);
const load=async()=>{const a=performance.now(),b=p.wasm.get(p.state.url);const same=await s.load(b,p.state.fingerprint,tuningValues(p.model.knobs));s.draw();return[performance.now()-a,b.length,same]};
await load();
const go=async()=>{const a=performance.now(),r=await p.refresh();if(!r.ok)return{bad:JSON.stringify(r.notes).slice(0,600)};const[l,size,same]=await load();
 return{total:Math.round(performance.now()-a),check:Math.round(r.times.check),clang:Math.round(r.times.clang),link:Math.round(r.times.link),load:Math.round(l),mb:+(size/1e6).toFixed(1),n:r.changed.length,kept:same,ms:r.ms,why:r.why?.slice(0,3)}};
for(const[k,[label,es]]of Object.entries(edits)){if(only&&only!=='all'&&!only.split(',').includes(k))continue;
 const save=new Map();for(const[f,a,b]of es){const F=path.join(G,f+'.lean');let x=fs.readFileSync(F,'utf8');if(!save.has(F))save.set(F,x);const i=x.lastIndexOf(a);if(i<0)throw Error(k+f+a);x=x.slice(0,i)+b+x.slice(i+a.length);fs.writeFileSync(F,x);}
 const r=await go();for(const[F,x]of save)fs.writeFileSync(F,x);
 const{ms,...q}=r;const top=ms&&Object.entries(ms).sort((a,b)=>b[1]-a[1]);
 console.log(JSON.stringify({game,k,label,...q,files:top?.length-1,top:top?.slice(0,4).map(x=>x.join(':')).join(' ')}));
 const t1=performance.now();await go();
 if(settleOpt!=='nosettle'){await p.refine();const t2=performance.now();await p.settle();console.error(k,'戻し',Math.round(t2-t1),'settle',Math.round(performance.now()-t2));}
}
p.compiler.stop();process.exit(0);
