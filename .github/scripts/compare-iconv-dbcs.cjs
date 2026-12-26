// Exhaustive short-sequence differential against iconv-lite 0.6.3.
// Compare exact UTF-16 units: eight families x every two-byte input,
// EUC-JP 8F-prefixed triples and every syntactic GB18030 four-byte pointer.
// Usage: node .github/scripts/compare-iconv-dbcs.cjs /path/to/iconv-lite [target]
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const dir = path.resolve(process.argv[2]);
const iconv = require(dir);
if (require(path.join(dir, 'package.json')).version !== '0.6.3')
  throw Error('Expected iconv-lite 0.6.3');
const families = ['shiftjis', 'cp936', 'gbk', 'gb18030', 'cp949', 'cp950', 'big5hkscs', 'eucjp'];
const target = process.argv[3] || 'js';
if (!['js','native','wasm','wasm-gc'].includes(target)) throw Error('Invalid target');
const repo = path.resolve(__dirname, '../..');
const temp = fs.mkdtempSync(path.join(repo, 'examples', 'r2_dbcs_probe_'));
let result;
try {
  fs.writeFileSync(path.join(temp, 'moon.pkg'), 'import { "CGYH/moonpostman/src/request" }\npkgtype(kind: "executable")\n');
  fs.writeFileSync(path.join(temp, 'main.mbt'), `
fn emit(out : StringBuilder, bytes : Array[Int], label : String) -> Unit {
  let text = @request.decode_response_bytes(bytes, Some(label))
  for n in 0..<text.length() {
    out.write_string(text.get(n).unwrap().to_int().to_string())
    out.write_char(',')
  }
  out.write_char(';')
}
fn main {
  for k, label in [${families.map(JSON.stringify).join(',')}] {
    for a in 0..<256 {
      let out = StringBuilder::new()
      for b in 0..<256 { emit(out, [a,b], label) }
      println(k.to_string() + "|" + a.to_string() + "|" + out.to_string())
    }
  }
  for a in 0..<256 {
    let out = StringBuilder::new()
    for b in 0..<256 { emit(out,[143,a,b],"eucjp") }
    println("8|" + a.to_string() + "|" + out.to_string())
  }
  for a in 129..<255 {
    for b in 48..<58 {
      let out = StringBuilder::new()
      for c in 129..<255 {
        for d in 48..<58 { emit(out,[a,b,c,d],"gb18030") }
      }
      println("9|" + ((a-129)*10+b-48).to_string() + "|" + out.to_string())
    }
  }
}
`);
  result = spawnSync('moon', ['run',path.relative(repo,temp),'--target',target], {
    cwd:repo, encoding:'utf8',maxBuffer:96*1024*1024
  });
} finally { fs.rmSync(temp,{recursive:true,force:true}); }
if (result.error || result.status !== 0) throw Error(result.error || result.stderr);
const seen = new Set(); let total = 0, mismatches = 0;
for (const line of result.stdout.split('\n')) {
  const m = line.match(/^(\d+)\|(\d+)\|(.*)$/);
  if (!m) continue;
  const k = +m[1], a = +m[2], key = k+':'+a;
  if (k > 9 || a >= (k === 9 ? 1260 : 256) || seen.has(key)) throw Error('Bad row '+key);
  seen.add(key);
  const label = k < 8 ? families[k] : k === 8 ? 'eucjp' : 'gb18030';
  const actual = m[3].split(';');
  if (actual.pop() !== '' || actual.length !== (k === 9 ? 1260 : 256)) throw Error('Bad row length '+key);
  for (let b=0;b<actual.length;b++) {
    const bytes = k < 8 ? [a,b] : k === 8 ? [143,a,b] :
      [129+Math.floor(a/10),48+a%10,129+Math.floor(b/10),48+b%10];
    const s = iconv.decode(Buffer.from(bytes),label);
    const exp = Array.from({length:s.length},(_,i)=>s.charCodeAt(i)+',').join('');
    if (actual[b] !== exp) {
      if (mismatches < 10) console.error({label,bytes,expected:exp,actual:actual[b]});
      mismatches++;
    }
    total++;
  }
}
if (seen.size !== 9*256+1260 || total !== 9*65536+1260*1260)
  throw Error('Incomplete probe: '+seen.size+' rows, '+total+' cases');
console.log(JSON.stringify({target,total,mismatches}));
if (mismatches) process.exitCode = 1;
