// Differential against actual SDK 5.3.1 / Faker 5.5.3 generators.
// Usage: TZ=UTC node .github/scripts/compare-v2-generators.cjs upstream [target] [report.json] [legacy|sdk]
// The injected random stream is identical for both sides; differences in
// consumption order/count are recorded separately from format/domain failures.
const fs=require('node:fs'),path=require('node:path'),cp=require('node:child_process'),assert=require('node:assert/strict');
process.env.TZ='UTC';
const upstream=path.resolve(process.argv[2]),target=process.argv[3]||'js';
const mode=process.argv[5]||'sdk'; assert.ok(['legacy','sdk'].includes(mode));
assert.equal(cp.execFileSync('git',['-C',upstream,'rev-parse','HEAD'],{encoding:'utf8'}).trim(),'42072b6c56ea9dc1c13406e974673151e8daa0b5');
assert.equal(require(path.join(upstream,'package.json')).version,'5.3.1');
assert.equal(require(path.join(upstream,'node_modules/@faker-js/faker/package.json')).version,'5.5.3');
const faker=require(path.join(upstream,'node_modules/@faker-js/faker/locale/en'));
const dynamic=require(path.join(upstream,'lib/superstring/dynamic-variables'));
const keys=Object.keys(dynamic).sort();
assert.equal(keys.length,118);
const N=64, clock=1735689601499;
const cases=[];
const originalDate=Date,originalRandom=Math.random,originalRand=faker.mersenne.rand;
try {
  global.Date=class extends originalDate {
    constructor(...args){super(...(args.length?args:[clock]));}
    static now(){return clock;}
  };
  for(const key of keys) for(let i=0;i<N;i++) {
    const seed=(Math.imul(i+1,2654435761)+0x12345678)>>>0;
    let state=seed,calls=0;
    const next=()=>{calls++;if(calls>100000)throw Error('Random draw limit');state=(Math.imul(state,1664525)+1013904223)>>>0;return state/4294967296;};
    Math.random=next;
    faker.mersenne.rand=(max=32768,min=0)=>Math.floor(next()*(max-min)+min);
    let expected;let rawType;
    try {const v=dynamic[key].generator(); expected=String(v);rawType=typeof v;}
    catch(e){expected=null;rawType='error';}
    cases.push({key,i,seed,expected,calls,rawType});
  }
}finally{global.Date=originalDate;Math.random=originalRandom;faker.mersenne.rand=originalRand;}
const repo=path.resolve(__dirname,'../..'),tmp=fs.mkdtempSync(path.join(repo,'examples','v2_probe_'));let r;
try{
  fs.writeFileSync(path.join(tmp,'moon.pkg'),'import { "CGYH/moonpostman/src/property" }\npkgtype(kind:"executable")\n');
  fs.writeFileSync(path.join(tmp,'main.mbt'),`fn main {
    let keys = [${keys.map(JSON.stringify).join(',')}]
    let seeds : Array[UInt] = [${cases.slice(0,N).map(c=>c.seed+'U').join(',')}]
    for key in keys {
      for i, seed in seeds {
        let state = [seed]
        let draws = [0]
        let g = @property.DynamicVariables::with_generators(
          fn() { ${clock}L },
          fn() {
            draws[0] += 1
            state[0] = state[0] * 1664525U + 1013904223U
            state[0].to_double() / 4294967296.0
          },
          fn() { "00000000-0000-4000-8000-000000000001" },
          sdk_draws=${mode==='sdk'},
        )
        let value = g.lookup(key)
        let output = match value { Some(v) => Json::string(v); None => Json::null() }
        println(key+"|"+i.to_string()+"|"+draws[0].to_string()+"|"+output.stringify())
      }
    }
  }`);
  r=cp.spawnSync('moon',['run',path.relative(repo,tmp),'--target',target],{cwd:repo,encoding:'utf8',timeout:120000,maxBuffer:20*1024*1024});
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
if(r.error||r.status!==0)throw Error(r.error||r.stderr);
const results=new Map();
for(const line of r.stdout.split('\n')){
  const m=line.match(/^(\$\w+)\|(\d+)\|(\d+)\|(.*)$/);if(!m)continue;
  const id=m[1]+':'+m[2];assert.ok(!results.has(id),id);
  results.set(id,{actual:JSON.parse(m[4]),draws:Number(m[3])});
}
assert.equal(results.size,cases.length);
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const stats={},diffs=[];
for(const c of cases){
  const m=results.get(c.key+':'+c.i);assert.ok(m);
  const s=stats[c.key]??={samples:0,exact:0,formatOnly:0,different:0,drawDifference:0,upstreamDistinct:new Set(),moonDistinct:new Set()};
  s.samples++;s.upstreamDistinct.add(c.expected);s.moonDistinct.add(m.actual);
  if(c.calls!==m.draws)s.drawDifference++;
  if(c.expected===m.actual)s.exact++;
  else if(['$guid','$randomUUID'].includes(c.key)&&uuid.test(c.expected)&&uuid.test(m.actual))s.formatOnly++;
  else{s.different++;diffs.push({...c,...m});}
}
for(const s of Object.values(stats)){
  s.upstreamDistinct=s.upstreamDistinct.size;s.moonDistinct=s.moonDistinct.size;
}
const summary={target,mode,drawDifferences:Object.values(stats).reduce((a,s)=>a+s.drawDifference,0),keys:keys.length,cases:cases.length,exact:Object.values(stats).reduce((a,s)=>a+s.exact,0),formatOnly:Object.values(stats).reduce((a,s)=>a+s.formatOnly,0),different:diffs.length,keysWithDifferences:Object.entries(stats).filter(([,s])=>s.different).length};
console.log(JSON.stringify(summary));
for(const [key,s] of Object.entries(stats))if(s.different)console.log(key,JSON.stringify(s),JSON.stringify(diffs.find(d=>d.key===key)));
if(process.argv[4])fs.writeFileSync(path.resolve(process.argv[4]),JSON.stringify({summary,stats,diffs},null,2));
if(mode==='sdk' && (summary.different || summary.drawDifferences || summary.formatOnly!==N))process.exitCode=1;
