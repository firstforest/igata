import fs from 'node:fs';import path from 'node:path';import {edits,apply} from './edits.mjs';
const [,,lab,game,only='all',ticks='2600']=process.argv,{Project}=await import(path.join(lab,'tools/dev.mjs')),{Runtime,Session,tuningValues}=await import(path.join(lab,'host/core.js'));
const G=path.join(lab,'games',game,'Game'),n=+ticks;const runs=[[10,0,480,270],[2,32,480,270]];for(let t=12;t<n;t+=30)runs.push([28,1,480,270],[2,65,480,270]);
for(const k of ['none',...Object.keys(edits)]){if(k!=='none'&&only!=='all'&&!only.split(',').includes(k))continue;const undo=k==='none'?()=>{}:apply(G,k);const p=new Project(game),r=await p.start(()=>{});undo();if(!r.ok){console.log(k,JSON.stringify(r.notes).slice(0,300));continue;}
 const s=new Session(await Runtime.load(fs.readFileSync(path.join(lab,'runtime/rt.wasm'))));await s.load(p.wasm.get(p.state.url),'a',tuningValues(p.model.knobs));s.open({seed:1,ticks:n,runs});s.seek(n);console.log(game,k,s.hash());p.compiler.stop();}
process.exit(0);
