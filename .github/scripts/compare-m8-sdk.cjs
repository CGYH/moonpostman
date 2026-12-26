// Independent strict Version and collection/group/item projection differential.
// Usage: node .github/scripts/compare-m8-sdk.cjs /path/to/postman-collection [target] [mismatches.json]
const fs=require('node:fs'),path=require('node:path'),{spawnSync}=require('node:child_process');
const dir=path.resolve(process.argv[2]),sdk=require(dir);
if(require(path.join(dir,'package.json')).version!=='5.3.1'||
   require(require.resolve('semver/package.json',{paths:[dir]})).version!=='7.7.1')throw Error('Wrong reference version');
const target=process.argv[3]||'js';
if(!['js','native','wasm','wasm-gc'].includes(target))throw Error('Invalid target');
const cases=[];
function add(kind,input){const ctor={version:sdk.Version,collection:sdk.Collection,group:sdk.ItemGroup,item:sdk.Item}[kind];cases.push({kind,input,expected:JSON.parse(JSON.stringify(new ctor(input).toJSON()))});}
const components=['0','1','2147483646','2147483647','2147483648','4294967295','4294967296','9007199254740990','9007199254740991','9007199254740992','9007199254740993','99999999999999999999999999999999','01','-1','1e4','01a',''];
for(const c of components)for(const i of [0,1,2]){
  let parts=['1','2','3'];parts[i]=c;const v=parts.join('.');
  for(const suffix of ['', '-beta.2+abc.001','-01','+'+'x'.repeat(241)])add('version',v+suffix);
}
for(const text of ['1.2.3','v1.2.3','V1.2.3','  v1.2.3  ','1.2.3-α','1.2.3+','1.2.3-','1.2.3-999999999999999999999999999999999999','1.2.3+'+'x'.repeat(250),'1.2.3+'+'x'.repeat(251),' '.repeat(251)+'1.2.3',' '.repeat(252)+'1.2.3','\ufeffv1.2.3\ufeff','\u00a01.2.3\u00a0','\u20281.2.3\u2029','\u00851.2.3\u0085'])add('version',text);
for(const v of [null,false,true,0,42,[],{},'',[1],{raw:'v1',major:1,minor:'2',patch:3,version:'custom',string:'legacy',_x:2,extra:9},{major:9007199254740991},{major:9007199254740992},{major:-1.5},{raw:null,major:null,minor:false,patch:'0001',version:null},{prerelease:[null,false,{}],build:[]},{prerelease:[null],build:[1,2]},{prerelease:'beta.2',build:{custom:2}}])add('version',v);
for(const value of [undefined,null,'','name',false,42]){
 const info={_postman_id:'root-id',version:'2147483648.1.2',_exporter_id:'exp',_custom:7,'x-extension':'extra',_:{explicit:1}};
 if(value!==undefined)info.name=value;
 add('collection',{info,_rootTag:'root',_:{tag:1},'x-root':1,item:[],auth:null});
}
for(const version of [undefined,null,'',false,'1.2.3','9007199254740991.0.0','9007199254740992.0.0',{major:1,minor:'2',patch:3,version:'custom',x:1},{major:null,prerelease:[1,2],build:[]},{}]){
 const info={id:'explicit',_postman_id:'other',name:'R',description:{content:'hello',type:'text/plain',x:1},_flag:true};
 if(version!==undefined)info.version=version;
 add('collection',{info,disabled:false,item:[],_meta:'ignored',_:{doc:1},protocolProfileBehavior:{disableBodyPruning:true}});
}
for(const description of [null,'','hello',{content:'doc',type:'text/plain',extra:1},{content:null},{},false,5]){
 add('collection',{id:'root',name:'R',_root:1,description,item:[]});
}
const item={id:'i',name:'I',_tag:'tag',_:{explicit:true},x:1,request:{url:'https://example.test/a',method:'GET',x:2},response:[{id:'r',code:200,body:'ok',_preview:'meta',x:9}],description:{content:'item',type:'text/plain',x:1}};
const group={id:'g',name:'G',_tag:'tag',_:{explicit:true},x:1,item:[item],description:{content:'group',type:'text/plain',x:1}};
add('item',item);add('group',group);add('collection',{info:{name:'Root',_postman_id:'c',_tag:'root'},item:[group,item],x:1});
const repo=path.resolve(__dirname,'../..'),tmp=fs.mkdtempSync(path.join(repo,'examples','m8_probe_'));let r;
try{
 fs.writeFileSync(path.join(tmp,'moon.pkg'),'import { "CGYH/moonpostman/src/request", "moonbitlang/core/json" }\npkgtype(kind:"executable")\n');
 const quote=s=>JSON.stringify(s).replace(/[\u007f-\uffff]/g,c=>'\\u{'+c.charCodeAt(0).toString(16)+'}');
 fs.writeFileSync(path.join(tmp,'main.mbt'),'fn main {\n for i, (kind, raw) in [\n'+cases.map(c=>'('+quote(c.kind)+','+quote(JSON.stringify(c.input))+')').join(',\n')+'\n] {\n let d = @json.parse(raw) catch { _ => abort("invalid JSON") }\n let result = match kind { "version" => @request.Version::new(d).to_sdk_json(); "collection" => @request.Collection::new(d).to_sdk_json(); "group" => @request.ItemGroup::new(d).to_sdk_json(); _ => @request.Item::new(d).to_sdk_json() }\n println(i.to_string()+"|"+result.stringify())\n }\n}\n');
 r=spawnSync('moon',['run',path.relative(repo,tmp),'--target',target],{cwd:repo,encoding:'utf8',maxBuffer:32*1024*1024});
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
if(r.error||r.status!==0)throw Error(r.error||r.stderr);
function canonical(o){if(Array.isArray(o))return o.map(canonical); if(o&&typeof o==='object')return Object.fromEntries(Object.keys(o).sort().map(k=>[k,canonical(o[k])]));return o;}
const seen=new Set(),mismatches=[];
for(const line of r.stdout.split('\n')){
 const m=line.match(/^(\d+)\|([\s\S]*)$/);if(!m)continue;const i=+m[1],c=cases[i];if(!c||seen.has(i))throw Error('Bad row '+i);seen.add(i);
 const actual=JSON.parse(m[2]);if(JSON.stringify(canonical(actual))!==JSON.stringify(canonical(c.expected)))mismatches.push({...c,actual});
}
if(seen.size!==cases.length)throw Error('Incomplete '+seen.size+'/'+cases.length);
if(process.argv[4])fs.writeFileSync(path.resolve(process.argv[4]),JSON.stringify(mismatches,null,2));
console.log(JSON.stringify({target,total:cases.length,mismatches:mismatches.length,byKind:Object.fromEntries(['version','collection','group','item'].map(k=>[k,{cases:cases.filter(c=>c.kind===k).length,mismatches:mismatches.filter(c=>c.kind===k).length}]))}));
