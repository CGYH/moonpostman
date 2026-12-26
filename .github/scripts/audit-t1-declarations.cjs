// Enumerate source call sites without executing upstream tests.
// Usage: node --expose-internals .github/scripts/audit-t1-declarations.cjs /path/to/postman-collection [output.csv]
// Uses public Acorn if installed; Node's bundled Acorn is an offline fallback.
const fs = require('node:fs'), path = require('node:path'), cp = require('node:child_process');
const crypto = require('node:crypto'), assert = require('node:assert/strict');
let acorn;
try { acorn = require('acorn'); }
catch { acorn = require('internal/deps/acorn/acorn/dist/acorn'); }
const upstream = path.resolve(process.argv[2]);
const head = cp.execFileSync('git',['-C',upstream,'rev-parse','HEAD'],{encoding:'utf8'}).trim();
assert.equal(head,'42072b6c56ea9dc1c13406e974673151e8daa0b5');
assert.equal(require(path.join(upstream,'package.json')).version,'5.3.1');
const unit = 'test/unit';
const files = cp.execFileSync('git',['-C',upstream,'ls-tree','-r','--name-only',head,unit],{encoding:'utf8'}).trim().split('\n').filter(f=>f.endsWith('.test.js')).map(f=>path.basename(f)).sort();
const rows = [];
const id = (n,name)=>n?.type==='Identifier' && n.name===name;
const itMember = (n,name)=>n?.type==='MemberExpression' && !n.computed && id(n.object,'it') && id(n.property,name);
function kind(n) {
  if (id(n,'it')) return 'it';
  if (id(n,'nodeIt')) return 'nodeIt';
  if (itMember(n,'skip')) return 'it.skip';
  if (itMember(n,'only')) return 'it.only';
  if (n?.type==='ConditionalExpression' && id(n.consequent,'it') && itMember(n.alternate,'skip')) return 'conditional-it';
  return null;
}
function visit(n, f, source) {
  if (!n || typeof n !== 'object') return;
  if (n.type==='CallExpression') {
    const k=kind(n.callee);
    if(k) {
      const {line,column}=n.loc.start;
      const hash=crypto.createHash('sha256').update(source.slice(n.start,n.end)).digest('hex');
      rows.push({file:f,line,column:column+1,kind:k,sha256:hash});
    }
  }
  for (const [key,value] of Object.entries(n)) {
    if (key==='loc') continue;
    if(Array.isArray(value)) for(const child of value) visit(child,f,source);
    else if(value && typeof value==='object' && 'type' in value) visit(value,f,source);
  }
}
for(const f of files) {
  const rel=unit+'/'+f;
  const source=cp.execFileSync('git',['-C',upstream,'show',head+':'+rel],{encoding:'utf8',maxBuffer:8*1024*1024});
  visit(acorn.parse(source,{ecmaVersion:'latest',sourceType:'script',locations:true}),f,source);
}
rows.sort((a,b)=>a.file.localeCompare(b.file)||a.line-b.line||a.column-b.column);
const counts={};
for(const row of rows)counts[row.kind]=(counts[row.kind]||0)+1;
console.log(JSON.stringify({head,files:files.length,total:rows.length,counts},null,2));
for(const f of files) console.log(f,rows.filter(r=>r.file===f).length);
for(const row of rows.filter(r=>r.kind!=='it'))console.log(row);
const csv='file,line,column,kind,sha256\n'+rows.map(r=>[r.file,r.line,r.column,r.kind,r.sha256].join(',')).join('\n')+'\n';
if(process.argv[3])fs.writeFileSync(process.argv[3],csv);
