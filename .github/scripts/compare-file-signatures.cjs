// Differential of public Response.content_info() against the pinned upstream
// Postman Collection 5.3.1 content-info and file-type 3.9.0, using the actual
// upstream signature expressions to generate positive/negative/truncated cases.
// Usage: node .github/scripts/compare-file-signatures.cjs /path/to/postman-collection [target] [mismatches.json]
const fs = require('node:fs');
const path = require('node:path');
const {spawnSync} = require('node:child_process');
const upstream = path.resolve(process.argv[2]);
const target = process.argv[3] || 'js';
if (!['js','native','wasm','wasm-gc'].includes(target)) throw Error('Invalid target');
if (require(path.join(upstream,'package.json')).version !== '5.3.1') throw Error('Expected Postman Collection 5.3.1');
const ftPath = require.resolve('file-type',{paths:[upstream]});
if (require(path.join(path.dirname(ftPath),'package.json')).version !== '3.9.0') throw Error('Expected file-type 3.9.0');
const contentInfo = require(path.join(upstream,'lib/content-info')).contentInfo;
const source = fs.readFileSync(ftPath,'utf8');
const regex = /if\s*\(([\s\S]*?)\)\s*\{\s*return\s*\{\s*ext:\s*'([^']+)',\s*mime:\s*'([^']+)'/g;
const rules = [];
// Parse the fixed upstream boolean expressions into disjunctions of conjunctions.
// No evaluation of source text is needed.
for (const m of source.matchAll(regex)) {
  // The first length guard returns null, not an ext; discard that preamble.
  let expr = m[1].split('return null;').pop().replace(/^\s*\}\s*if\s*\(/,'').trim();
  expr = expr.replace(/buf\[3\]\.toString\(16\)\[0\] === 'b'/g,'(buf[3] === 0x0b || buf[3] === 0xb0)');
  const toks = expr.match(/buf\[\d+\]\s*===\s*0x[0-9a-f]+|&&|\|\||[()]/gi);
  if (!toks || expr.replace(/buf\[\d+\]\s*===\s*0x[0-9a-f]+|&&|\|\||[()]|\s+/gi,'') !== '') throw Error('Unsupported expression '+expr);
  let i=0;
  function atom() {
    if (toks[i] === '(') {
      i++; const a = or();
      if (toks[i++] !== ')') throw Error('Expected )');
      return a;
    }
    const a=toks[i++]?.match(/buf\[(\d+)\]\s*===\s*(0x[\da-f]+)/i);
    if (!a) throw Error('Expected byte predicate');
    return [[[+a[1],Number(a[2])]]];
  }
  function and() {
    let a=atom();
    while(toks[i]==='&&'){i++;const b=atom();a=a.flatMap(x=>b.map(y=>[...x,...y]));}
    return a;
  }
  function or(){let a=and();while(toks[i]==='||'){i++;a=[...a,...and()];}return a;}
  const alternatives=or();
  if(i!==toks.length) throw Error('Unparsed condition '+expr);
  rules.push({ext:m[2],mime:m[3],alternatives});
}
if(rules.length!==58) throw Error('Unexpected signature count '+rules.length);
const vectors=new Map();
function add(name,b){const key=Buffer.from(b).toString('hex');if(!vectors.has(key))vectors.set(key,{name,bytes:[...b]});}
for(const {ext,alternatives} of rules) for(const [i,conds] of alternatives.entries()){
  const n=Math.max(...conds.map(c=>c[0]))+1;
  const b=Buffer.alloc(n,0);
  for(const [p,v] of conds)b[p]=v;
  add(ext+'-'+i,b);
  add(ext+'-'+i+'-padded',Buffer.concat([b,Buffer.from([37,123,255])]));
  for(let len=0;len<n;len++)add(ext+'-'+i+'-trunc-'+len,b.subarray(0,len));
  for(const [p,v] of conds){const bad=Buffer.from(b);bad[p]=v^0xff;add(ext+'-'+i+'-mut-'+p,bad);}
}
for(const b of [[1],[1,2],[0,0,1,11],[0,0,1,176],[0,0,1,191],[0,0,1,192],[0,0,1,10]])add('boundary',b);
const variants=['buffer','base64','stream-array','body-array','indexed','arraybuffer','body-string'];
const cases=[];let upstreamErrors=0;
for(const {name,bytes} of vectors.values())for(const variant of variants){
  const b=Buffer.from(bytes);let definition={},stream,body;
  if(variant==='buffer'){definition.stream={type:'Buffer',data:bytes};stream=b;}
  else if(variant==='base64'){definition.stream={type:'Base64',data:b.toString('base64')};stream=b;}
  else if(variant==='stream-array'){definition.stream=bytes;stream=bytes;}
  else if(variant==='body-array'){definition.body=bytes;stream=body=bytes;}
  else if(variant==='indexed'){definition.stream={length:bytes.length,...Object.fromEntries(bytes.map((v,i)=>[i,v]))};stream=definition.stream;}
  else if(variant==='arraybuffer'){stream=Uint8Array.from(bytes).buffer;}
  else if(variant==='body-string'){definition.body=b.toString('latin1');body=definition.body;}
  try{const ex=contentInfo({headers:{get:()=>undefined},stream,body});cases.push({name,variant,bytes,definition,expected:ex});}
  catch{upstreamErrors++;}
}
const repo=path.resolve(__dirname,'../..'),temp=fs.mkdtempSync(path.join(repo,'examples','r3_probe_'));
let result;
try{
  fs.writeFileSync(path.join(temp,'moon.pkg'),'import { "CGYH/moonpostman/src/request", "moonbitlang/core/json" }\npkgtype(kind:"executable")\n');
  // Native JSON parser does not accept JS JSON's bare C1 chars in source.
  const quote=s=>JSON.stringify(s).replace(/[\u007f-\uffff]/g,c=>'\\u{'+c.charCodeAt(0).toString(16)+'}');
  fs.writeFileSync(path.join(temp,'main.mbt'),`fn main {\n let defs : Array[String] = [\n`+cases.map(c=>quote(JSON.stringify(c.definition))).join(',\n')+`\n]\n let ab : Array[Array[Int]] = [\n`+cases.map(c=>c.variant==='arraybuffer'?'['+c.bytes.join(',')+']':'[]').join(',\n')+`\n]\n let types = [`+cases.map(c=>c.variant==='arraybuffer'?'true':'false').join(',')+`]
 for i, raw in defs {
   let definition = @json.parse(raw) catch { _ => abort("invalid test json") }
   let r = if types[i] { @request.Response::new_with_stream(definition, @request.ResponseStreamInput::ArrayBuffer(ab[i])) } else { @request.Response::new(definition) }
   let info = r.content_info()
   let fields = [info.content_type, info.mime_type, info.mime_format, info.charset, info.file_extension, info.file_name]
   println(i.to_string()+"|"+fields.map(fn(v){v.unwrap_or("")}).join("|"))
 }
}
`);
  result=spawnSync('moon',['run',path.relative(repo,temp),'--target',target],{cwd:repo,encoding:'utf8',maxBuffer:64*1024*1024});
}finally{fs.rmSync(temp,{recursive:true,force:true});}
if(result.error||result.status!==0)throw Error(result.error||result.stderr);
const seen=new Set(),mismatches=[],fields=['contentType','mimeType','mimeFormat','charset','fileExtension','fileName'];
for(const line of result.stdout.split('\n')) {
 const m=line.match(/^(\d+)\|(.*)$/);if(!m)continue;
 const i=+m[1],c=cases[i];if(!c||seen.has(i))throw Error('Invalid row '+i);seen.add(i);
 const vals=m[2].split('|'),actual=Object.fromEntries(fields.map((f,j)=>[f,vals[j]]).filter(([,v])=>v));
 if(fields.some(f=>actual[f]!==c.expected[f]))mismatches.push({...c,actual});
}
if(seen.size!==cases.length)throw Error('Incomplete results '+seen.size+'/'+cases.length);
if(process.argv[4])fs.writeFileSync(path.resolve(process.argv[4]),JSON.stringify(mismatches,null,2));
console.log(JSON.stringify({target,signatures:rules.length,vectors:vectors.size,representations:variants.length,cases:cases.length,upstreamErrors,mismatches:mismatches.length,byVariant:Object.fromEntries(variants.map(v=>[v,mismatches.filter(m=>m.variant===v).length]))}));
