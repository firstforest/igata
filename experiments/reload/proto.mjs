import fs from 'node:fs';import path from 'node:path';import {spawn,execFile} from 'node:child_process';import readline from 'node:readline';
import {edits,apply} from './edits.mjs';
const [,,lab,game,only='all',level='-O0',ticks='600',hot='hot']=process.argv;
const L=process.env.IGATA_LEAN,G=path.join(lab,'games',game),W=path.join('/tmp/proto',game);fs.rmSync(W,{recursive:true,force:true});fs.mkdirSync(W,{recursive:true});
const {Runtime,Session,tuningValues}=await import(path.join(lab,'host/core.js'));
const run=(c,a)=>new Promise((ok,no)=>execFile(c,a,{maxBuffer:1<<26},(e,o,r)=>e?no(new Error(r.slice(0,3000)||String(e))):ok(o)));
const at=p=>path.join(lab,p),flags=['--target=wasm32-unknown-emscripten','-fPIC','-DNDEBUG','-w','-mbulk-memory','-nostdinc','-fvisibility=default','-ffp-contract=off','-isystem',at('runtime/include'),'-isystem',at('runtime/include/libc'),'-isystem',L+'/include/clang'];
const obj=l=>at('.igata/obj/'+(l==='-O0'?'quick':'good')),cc=(c,o,l)=>run(L+'/bin/clang',[...flags,l,'-include-pch',obj(l)+'/lean.pch','-c',c,'-o',o]);
const link=(objs,out)=>run(L+'/bin/ld.lld',['-flavor','wasm','-shared','--experimental-pic','--unresolved-symbols=import-dynamic','--no-entry','--export-dynamic','--strip-debug','-o',out,...objs]);
const sizes={'lean_object*':4,double:8,uint8_t:1,uint16_t:2,uint32_t:4,uint64_t:8,size_t:4,float:4};
const shapes=new Map();
function floats(src){const known=new Map();for(const[,v,n,b]of src.matchAll(/^(v_\w+) = (?:lean_unsigned_to_nat\((\d+)u\)|([01]));$/gm))known.set(v,known.has(v)&&known.get(v)!==(n??b)?null:n??b);
 return src.replace(/^(v_\w+ = )l_Float_ofScientific\((v_\w+), (v_\w+), (v_\w+)\);$/gm,(all,to,m,s,e)=>{const[a,b,c]=[m,s,e].map(v=>known.get(v));return a==null||c==null?all:`${to}${b==='1'?`${a}e-${c}`:b==='0'?`${a}e${c}`:`${s} ? ${a}e-${c} : ${a}e${c}`};`;});}
function cook({id,c}){
 c=floats(c).replaceAll('_G_initialized','_G_'+id).replace(/^LEAN_EXPORT const /gm,'LEAN_EXPORT ').replace(/^extern const /gm,'extern ');
 for(const[,t,n]of c.matchAll(/^LEAN_EXPORT (\S+) (\w+)(?: = .*)?;$/gm))shapes.set(n,sizes[t]??4);
 if(hot==='hot')c=c.replace(/^LEAN_EXPORT (\S+) (\w+)\((.*)\)\s*\{$/gm,(all,t,n,ps)=>{if(n.startsWith('initialize_'))return all;const names=ps?ps.split(',').map(p=>p.trim().match(/(\w+)$/)[1]):[];
  return `${t} (*hot_${n})(${ps||'void'});\n${all}\nif (__builtin_expect(hot_${n} != 0, 0)) return hot_${n}(${names.join(', ')});`;});
 return c;}
const boot=(ids,name)=>ids.map(i=>`lean_object*initialize_P_n${i}(uint8_t);`).join('\n')+`\nvoid ${name}(void){${ids.map(i=>`lean_dec(initialize_P_n${i}(1));`).join('\n')}}\n`;
// --- 読み込みと差し替え
const needs=m=>{const[s]=WebAssembly.Module.customSections(m,'dylink.0'),b=new Uint8Array(s);let p=0;const u=()=>{let r=0,s=0,c;do{c=b[p++];r|=(c&127)<<s;s+=7}while(c&128);return r};while(p<b.length){const k=b[p++],e=u()+p;if(k===1)return{memory:u(),align:u(),table:u()};p=e}return{memory:0,table:0}};
class Live{fnNow=new Map();dataNow=new Map();mods=[];
 constructor(rt){this.rt=rt;}
 async patch(bytes){const{x}=this.rt,module=await WebAssembly.compile(bytes),need=needs(module),table=x.__indirect_function_table;
  const base=(x.malloc(need.memory+64)+15)&~15;new Uint8Array(x.memory.buffer,base,need.memory).fill(0);const slots=table.grow(need.table||1);
  const env={memory:x.memory,__indirect_function_table:table,__memory_base:base,__table_base:slots,__stack_pointer:x.__stack_pointer},mem={},fn={},later=[];let me;
  const f=n=>this.fnNow.get(n)??x[n],miss=n=>{throw Error('ない '+n)};
  for(const i of WebAssembly.Module.imports(module)){
   if(i.module==='env'){if(i.name in env)continue;env[i.name]=i.name==='lean_initialize_runtime_module'?()=>0:f(i.name)??miss(i.name);}
   else if(i.module==='GOT.mem'){const g=mem[i.name]=new WebAssembly.Global({value:'i32',mutable:true},0);later.push(()=>{g.value=me[i.name]?me[i.name].value+base:this.dataNow.get(i.name)??x[i.name]?.value??miss(i.name);});}
   else{const g=fn[i.name]=new WebAssembly.Global({value:'i32',mutable:true},0);later.push(()=>{const k=table.grow(1);table.set(k,me[i.name]??f(i.name)??miss(i.name));g.value=k;});}}
  me=(await WebAssembly.instantiate(module,{env,'GOT.mem':mem,'GOT.func':fn})).exports;for(const g of later)g();me.__wasm_apply_data_relocs?.();me.__wasm_call_ctors?.();
  me.patch_boot();
  const u8=new Uint8Array(x.memory.buffer),dv=new DataView(x.memory.buffer);let swapped=0;
  for(const[n,v]of Object.entries(me)){if(n.startsWith('hot_')||n==='patch_boot'||n.startsWith('__'))continue;
   if(typeof v==='function'){let k=0;for(const m of this.mods){const h=m.e['hot_'+n];if(!h)continue;if(!k){k=table.grow(1);table.set(k,v);swapped++;}dv.setUint32(h.value+m.base,k,true);}this.fnNow.set(n,v);}
   else{const size=shapes.get(n);if(size)for(const m of this.mods)if(m.e[n])u8.copyWithin(m.e[n].value+m.base,v.value+base,v.value+base+size);this.dataNow.set(n,v.value+base);}}
  this.mods.push({e:me,base});return swapped;}
 adopt(e,base){this.mods.push({e,base});for(const[n,v]of Object.entries(e))if(typeof v==='function')this.fnNow.set(n,v);else if(v instanceof WebAssembly.Global)this.dataNow.set(n,v.value+base);}}
// --- 型検査の常駐
const start=performance.now(),lean=spawn(L+'/bin/lean',['--run',path.join(import.meta.dirname,'Proto.lean')],{cwd:G,env:{...process.env,LEAN_PATH:at('.igata/lib')},stdio:['pipe','pipe','inherit']});
const lines=[],waits=[];readline.createInterface({input:lean.stdout}).on('line',l=>waits.length?waits.shift()(l):lines.push(l));const next=()=>lines.length?Promise.resolve(lines.shift()):new Promise(r=>waits.push(r));
lean.on('exit',(c,g)=>{if(c||g){console.log('lean終了',c,g);process.exit(1)}});
const first=JSON.parse(await next());console.error(game,'検査',((performance.now()-start)/1e3).toFixed(1),'秒 部品',first.nodes,'封のない物',first.open,'封の計算',first.sealMs);
if(only==='seal'){console.log(first.names);process.exit(0);}
const files=[...new Set(first.chunks.map(c=>c.file))],objs=[];let q=[...files];
await Promise.all([0,1,2,3].map(async()=>{while(q.length){const f=q.shift(),mine=first.chunks.filter(c=>c.file===f&&c.c);const c=path.join(W,f+'.c');fs.writeFileSync(c,mine.map(cook).join('\n'));await cc(c,path.join(W,f+'.o'),level);objs.push(path.join(W,f+'.o'));}}));
const ids=first.chunks.filter(c=>c.c).map(c=>c.id);fs.writeFileSync(path.join(W,'modules.c'),`extern lean_object*initialize_Igata(uint8_t);\n`+boot(ids,'game_nodes')+`void game_modules(void){lean_dec(initialize_Igata(1));game_nodes();}`);await cc(path.join(W,'modules.c'),path.join(W,'modules.o'),'-O1');
const parts=['glue','Igata.Basic','Igata.Traits','Igata.Crowd','Igata.Grid','Igata.Draw','Igata.Ui','Igata.Sound','Igata.Test','Igata.Knob','Igata'].map(m=>obj('-O1')+'/'+m+'.o');
await link([...parts,path.join(W,'modules.o'),...objs],path.join(W,'game.wasm'));
const gameBytes=fs.readFileSync(path.join(W,'game.wasm'));
const {edits:_}={};const knobs=[2.4,1.0,24,2,600,34,8,0.35,1.0,0x141c2f,0x5eead4,0xb5446e],knobs2=[...knobs.slice(0,11),0.5,knobs[11]];
export async function open_(){const rt=await Runtime.load(fs.readFileSync(at('runtime/rt.wasm')));const grow=rt.x.malloc;let base=0;const wrapped={...rt.x,malloc:n=>{const p=grow(n);if(!base)base=(p+15)&~15;return p;}};const real=rt.x;rt.x=wrapped;const s=new Session(rt);await s.load(gameBytes,'a',knobs);rt.x=real;const live=new Live(rt);live.adopt(s.game,base);return{s,live};}
const play=(s,n)=>{const runs=[[10,0,480,270],[2,32,480,270]];for(let t=12;t<n;t+=30)runs.push([28,1,480,270],[2,65,480,270]);s.open({seed:1,ticks:n,runs});s.seek(n);return s.hash();};
if(only==='bench'){const{s}=await open_();play(s,3000);const a=performance.now();s.restart();s.seek(3000);console.log(hot,level,((performance.now()-a)/3000).toFixed(4),'ms/step',s.hash(),(gameBytes.length/1e6).toFixed(2)+'MB');process.exit(0);}
let world=await open_();const h0=play(world.s,+ticks);console.error('基準の指紋',h0);
async function change(){const t0=performance.now();lean.stdin.write('update\n');const r=JSON.parse(await next()),t1=performance.now();if(!r.ok)return{bad:r.text.slice(0,600),why:r.why};
 const ch=r.chunks.filter(c=>c.c);let t2=t1,t3=t1,swapped=0;if(ch.length){
 const groups=[];let size=0;for(const c of ch){if(!groups.length||size>60000&&groups.length<4){groups.push([]);size=0;}groups.at(-1).push(c);size+=c.c.length;}
 const os=await Promise.all(groups.map(async(g,i)=>{const c=path.join(W,`patch${i}.c`);fs.writeFileSync(c,g.map(cook).join('\n')+(i===0?boot(ch.map(c=>c.id),'patch_boot'):''));await cc(c,c+'.o','-O0');return c+'.o';}));t2=performance.now();
 await link(os,path.join(W,'patch.wasm'));t3=performance.now();swapped=await world.live.patch(fs.readFileSync(path.join(W,'patch.wasm')));}
 const s=world.s;if(r.typed?.length)s.tune(r.typed.some(n=>n.startsWith('Game.Tuning'))?(current==='knob'?knobs2:knobs):knobs);if(r.restart)s.restart();s.draw();const t4=performance.now();
 return{total:Math.round(t4-t0),check:Math.round(t1-t0),clang:Math.round(t2-t1),link:Math.round(t3-t2),load:Math.round(t4-t3),elabbed:r.elabbed,kernel:r.kernel,reinit:r.reinit,nodes:r.nodes,swapped,restart:r.restart,us:r.us,why:r.why};}
let current='';
for(const k of Object.keys(edits)){if(only!=='all'&&!only.split(',').includes(k))continue;current=k;
 const undo=apply(path.join(G,'Game'),k);const r=await change();if(!r.bad)r.hash=play(world.s,+ticks);undo();const{why,us,...q}=r;
 console.log(JSON.stringify({game,k,...q,ms:us&&Object.fromEntries(Object.entries(us).map(([a,b])=>[a,+(b/1000).toFixed(1)])),why:why?.slice(0,3),hits:['Rank','Seven','Simp','Magic','Spare','Option','Open','Attr','Alias','Notation','Local'].filter(n=>why?.some(w=>w.includes('def use'+n)||w.includes('theorem use'+n)))}));
 current='';if(r.bad)continue;const b=await change();const h=b.bad?b.bad:play(world.s,+ticks);console.error('  戻し',b.total,h===h0?'一致':'不一致 '+h);}
process.exit(0);
