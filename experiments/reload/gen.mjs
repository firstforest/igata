import fs from 'node:fs';import path from 'node:path';
const [,,lab,n_,shape,name]=process.argv,N=+n_,src=path.join(lab,'games/mure'),out=path.join(lab,'games',name);
fs.rmSync(out,{recursive:true,force:true});fs.mkdirSync(path.join(out,'Game'),{recursive:true});
for(const f of ['lakefile.toml','lean-toolchain'])fs.copyFileSync(path.join(src,f),path.join(out,f));
const read=f=>fs.readFileSync(path.join(src,'Game',f+'.lean'),'utf8');
const layers=['Enemy','Hero','World','Stage','Move','Strike','Settle','Screen','Step','Look','Hear'],shared=['Traits','Tuning'];
const ids=Array.from({length:N-1},(_,i)=>'W'+String(i+1).padStart(2,'0'));
const split=t=>{const i=[...t.matchAll(/^import .*$/gm)].at(-1);const e=i.index+i[0].length;return[t.slice(0,e).split('\n').filter(Boolean),t.slice(e)]};
const wing=(l,w)=>{let[im,b]=split(read(l));b=b.replace('namespace Game','namespace Game.'+w).replace(/end Game\s*$/,`end Game.${w}\n`).replace(/@\[export \w+\]\s*/g,'').replace(/^open Igata/m,'open Game Igata');
  im=im.map(x=>x.replace(/^import Game\.(\w+)/,(a,m)=>shared.includes(m)?a:`import Game.${w}${m}`));if(l==='World'&&process.argv[6])b=b.replace(/end Game\.\w+\s*$/,x=>'printable World\n'+x);return[im,b]};
const base=l=>{let[im,b]=split(read(l));const lc=ids.map(w=>w.toLowerCase());
  if(l==='World'){b=b.replace('  phase : Phase\n',`  phase : Phase\n${ids.map((w,i)=>`  /-- 区${w} -/\n  ${lc[i]} : ${w}.World\n`).join('')}`);im.push(...ids.map(w=>`import Game.${w}World`));}
  if(l==='Step'){b=b.replace('phase := .title .boot }',`phase := .title .boot${ids.map((w,i)=>`, ${lc[i]} := ${w}.init seed`).join('')} }`).replace('let { rng, phase } := w','let { rng, phase, .. } := w').replace('({ rng, phase }, cues)',`({ rng, phase${ids.map((w,i)=>`, ${lc[i]} := (${w}.step w.${lc[i]} i).1`).join('')} }, cues)`);im.push(...ids.map(w=>`import Game.${w}Step`));}
  if(l==='Look'){b=b.replace('render (drawWorld w)',`render do\n${ids.map((w,i)=>`  ${w}.drawWorld w.${lc[i]}\n`).join('')}  drawWorld w`);im.push(...ids.map(w=>`import Game.${w}Look`));}
  return[im,b]};
const put=(f,im,b)=>fs.writeFileSync(path.join(out,'Game',f+'.lean'),[...new Set(im)].join('\n')+'\n'+b);
for(const l of shared)fs.writeFileSync(path.join(out,'Game',l+'.lean'),read(l));
fs.writeFileSync(path.join(out,'Game/Dump.lean'),read('Dump'));
for(const l of layers){const ws=ids.map(w=>wing(l,w));const b=base(l);
  if(shape==='wide'){ws.forEach(([im,x],i)=>put(ids[i]+l,im,x));put(l,...b);}
  else{const fix=im=>im.map(x=>x.replace(/Game\.W\d\d(\w+)/,'Game.$1')).filter(x=>x!=='import Game.'+l);put(l,fix([...ws.flatMap(x=>x[0]),...b[0]]),ws.map(([,x])=>x.replace(/^(namespace .*)$/m,`section\n$1`)+'end\n').join('')+b[1]);}}
