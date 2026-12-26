// Compare current-object resolution against pinned Postman Collection 5.3.1.
// Usage: node .github/scripts/compare-v6-resolution.cjs /path/to/postman-collection [target] [mismatches.json]
const fs=require('node:fs'),path=require('node:path'),{spawnSync}=require('node:child_process');
const upstream=path.resolve(process.argv[2]),sdk=require(upstream);
if(require(path.join(upstream,'package.json')).version!=='5.3.1')throw Error('Wrong upstream');
const target=process.argv[3]||'js';
if(!['js','native','wasm','wasm-gc'].includes(target))throw Error('Invalid target');
const cases=[];
const roots=[
 [{key:'host',value:'root.test'},{key:'path',value:'a'},{key:'x',value:'root'}],
 [{key:'host',value:'a'},{key:'host',value:'b'},{key:'host',value:'disabled',disabled:true},{key:'path',value:'{{x}}'},{key:'x',value:'recursive'}],
 [{key:'host',value:'{{missing}}'},{key:'path',type:'array',value:['a','b']},{key:'x',value:null}],
 [{key:'host',type:'number',value:0},{key:'path',type:'boolean',value:false},{key:'x',value:''}],
 [],
 [{key:'host',value:'{{x}}'},{key:'x',value:'{{host}}'},{key:'path',value:'🌙'}],
];
for(const variables of roots)for(const own of [false,true]){
 const req={method:'POST',url:'https://{{host}}/{{path}}?a={{x}}',header:[{key:'X',value:'{{x}}/🌙/{{missing}}'}],body:{mode:'raw',raw:'{{x}} {{path}}'},'x-request':'{{x}}'};
 const item={id:'i',name:'item-{{x}}',request:req,response:[{id:'r',code:200,body:'{{host}}/{{path}}/{{x}}',_note:'{{x}}'}],'x-item':'{{x}}'};
 if(own){req.variable=[{key:'host',value:'request'}];item.variable=[{key:'path',value:'item'}];}
 const def={info:{_postman_id:'c',name:'{{x}}',_tag:'{{host}}','x-info':'{{path}}'},variable:variables,item:[{id:'f',name:'folder-{{path}}',variable:[{key:'path',value:'folder'}],item:[item]}],_rootTag:'{{x}}','x-root':'{{x}}'};
 const external={info:{_postman_id:'s'},variable:[{key:'host',value:'external'},{key:'path',value:'outside'},{key:'x',value:'scope'}],item:[]};
 for(const kind of ['collection','group','item','request','response'])for(const mode of ['noarg','override','scope','ignore']){
   const c=new sdk.Collection(def),f=c.items.one('f'),i=f.items.one('i');
   const obj={collection:c,group:f,item:i,request:i.request,response:i.responses.one('r')}[kind];
   const overrides=[{host:'override.host',path:'override',x:'override',missing:'fallback'}];
   const scope=new sdk.Collection(external);
   let expected;
   try{const value=mode==='noarg'?obj.toObjectResolved():mode==='override'?obj.toObjectResolved(null,overrides):mode==='scope'?obj.toObjectResolved(scope,overrides):obj.toObjectResolved(null,overrides,{ignoreOwnVariables:true});
    expected=JSON.parse(JSON.stringify(value));}catch(e){expected={error:true};}
   cases.push({def,external,kind,mode,overrides,expected});
 }
}
const repo=path.resolve(__dirname,'../..'),tmp=fs.mkdtempSync(path.join(repo,'examples','v6_probe_'));let r;
try{
 fs.writeFileSync(path.join(tmp,'moon.pkg'),'import { "CGYH/moonpostman/src/request", "CGYH/moonpostman/src/property", "moonbitlang/core/json" }\npkgtype(kind:"executable")\n');
 const q=s=>JSON.stringify(s).replace(/[\u007f-\uffff]/g,c=>'\\u{'+c.charCodeAt(0).toString(16)+'}');
 // Quote supplementary characters as actual UTF-8; MoonBit scalar escapes do
 // not accept separate surrogate halves. JSON stringify retains valid pairs.
 const quote=s=>JSON.stringify(s).replace(/[\u007f-\ud7ff\ue000-\uffff]/g,c=>'\\u{'+c.charCodeAt(0).toString(16)+'}');
 const src=`fn main {
 for n, (raw, ext, kind, mode, over) in [
 ${cases.map(c=>'('+[JSON.stringify(c.def),JSON.stringify(c.external),c.kind,c.mode,JSON.stringify(c.overrides)].map(quote).join(',')+')').join(',\n')}
 ] {
  let d = @json.parse(raw) catch { _ => abort("fixture") }
  let e = @json.parse(ext) catch { _ => abort("fixture") }
  let o = @json.parse(over) catch { _ => abort("fixture") }
  let c = @request.Collection::new(d)
  let external = @request.Collection::new(e)
  let f = match c.one_deep("f") { Some(@request.GroupEntry::GroupItem(g)) => g; _ => abort("folder") }
  let i = match f.one_deep("i") { Some(@request.GroupEntry::RequestItem(item)) => item; _ => abort("item") }
  let req = i.ensure_request()
  let resp = i.responses().one("r").unwrap()
  let scope : &@property.PropertyOwner? = if mode == "scope" { Some(external) } else { None }
  let overrides : Array[&@property.VariableSource] = []
  if mode != "noarg" && o is Json::Array(values) {
    for v in values { overrides.push(@property.VariableSnapshot::from_json(v)) }
  }
  let ignore = mode == "ignore"
  let value = (try {
   match kind {
    "collection" => c.to_sdk_object_resolved(scope?, overrides~, ignore_own_variables=ignore)
    "group" => f.to_sdk_object_resolved(scope?, overrides~, ignore_own_variables=ignore)
    "item" => i.to_sdk_object_resolved(scope?, overrides~, ignore_own_variables=ignore)
    "request" => req.to_sdk_object_resolved(scope?, overrides~, ignore_own_variables=ignore)
    _ => resp.to_sdk_object_resolved(scope?, overrides~, ignore_own_variables=ignore)
   }
  } catch { _ => Json::object({"error":Json::boolean(true)}) })
  println(n.to_string()+"|"+value.stringify())
 }
}
`;
 fs.writeFileSync(path.join(tmp,'main.mbt'),src);
 r=spawnSync('moon',['run',path.relative(repo,tmp),'--target',target],{cwd:repo,encoding:'utf8',maxBuffer:64*1024*1024});
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
if(r.error||r.status!==0)throw Error(r.error||r.stderr);
function canonical(o){if(Array.isArray(o))return o.map(canonical);if(o&&typeof o==='object')return Object.fromEntries(Object.keys(o).sort().map(k=>[k,canonical(o[k])]));return o;}
const seen=new Set(),mismatches=[];
for(const l of r.stdout.split('\n')){const m=l.match(/^(\d+)\|([\s\S]*)$/);if(!m)continue;const n=+m[1],c=cases[n];if(!c||seen.has(n))throw Error('Bad row '+n);seen.add(n);const actual=JSON.parse(m[2]);if(JSON.stringify(canonical(actual))!==JSON.stringify(canonical(c.expected)))mismatches.push({...c,actual});}
if(seen.size!==cases.length)throw Error('Incomplete '+seen.size+'/'+cases.length);
if(process.argv[4])fs.writeFileSync(path.resolve(process.argv[4]),JSON.stringify(mismatches,null,2));
console.log(JSON.stringify({target,cases:cases.length,mismatches:mismatches.length,byKind:Object.fromEntries(['collection','group','item','request','response'].map(k=>[k,mismatches.filter(x=>x.kind===k).length])),byMode:Object.fromEntries(['noarg','override','scope','ignore'].map(k=>[k,mismatches.filter(x=>x.mode===k).length]))}));
