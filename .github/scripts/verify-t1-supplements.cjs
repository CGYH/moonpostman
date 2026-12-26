// Reference witnesses corresponding to newly verified T1 rows.
// Usage: node .github/scripts/verify-t1-supplements.cjs path/to/postman-collection
const assert=require('node:assert/strict'),path=require('node:path'),fs=require('node:fs');
const dir=path.resolve(process.argv[2]), sdk=require(dir);
assert.equal(require(path.join(dir,'package.json')).version,'5.3.1');
const util=require(path.join(dir,'lib/util'));
assert.equal(util.bufferOrArrayBufferToBase64('random'),'cmFuZG9t');
assert.equal(util.bufferOrArrayBufferToBase64(new ArrayBuffer()),'');
const dynamic=require(path.join(dir,'lib/superstring/dynamic-variables'));
const keys=Object.keys(dynamic).sort();
const data=fs.readFileSync(path.resolve(__dirname,'../../src/property/dynamic_faker_data.mbt'),'utf8');
const block=data.match(/fn dynamic_faker_all_keys\(\).*?\{([\s\S]*?)\n\}/)[1];
const moonKeys=[...block.matchAll(/"([^"]+)"/g)].map(m=>m[1]).sort();
assert.deepEqual(moonKeys,keys);
assert.equal(keys.length,118);
for (const key of keys) {
  assert.equal(typeof dynamic[key].description,'string');
  assert.equal(typeof dynamic[key].generator,'function');
  assert.ok(key.startsWith('$'));
  assert.notEqual(dynamic[key].generator(),undefined,key);
}
// Two raw numeric-return declarations remain DIFFERENT from MoonBit's
// string-valued lookup; the numeric text/range have typed test coverage.
assert.equal(typeof dynamic.$randomInt.generator(),'number');
assert.equal(typeof dynamic.$timestamp.generator(),'number');
assert.match(dynamic.$isoTimestamp.generator(),/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/);
assert.match(dynamic.$guid.generator(),/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i);
assert.equal(dynamic.$randomPhoneNumber.generator().length,12);
assert.ok(dynamic.$randomPhoneNumberExt.generator().length>=14);
assert.ok([2,3].includes(dynamic.$randomLocale.generator().length));
assert.ok(dynamic.$randomWords.generator().split(' ').length>=2);
assert.notEqual(dynamic.$randomFilePath.generator(),null);
assert.notEqual(dynamic.$randomDirectoryPath.generator(),null);
assert.match(dynamic.$randomAvatarImage.generator(),/^https:\/\/(avatars\.githubusercontent\.com|cloudflare-ipfs\.com)\/.+/);
const fixtures=[
  [{name:'foo',value:'fooTest'},'foo=fooTest'],
  [{name:'foo',value:'fooTest',expires:'14 Jun 2017 00:00:00 PDT'},'foo=fooTest; Expires=Wed, 14 Jun 2017 07:00:00 GMT'],
  [{name:'foo',value:'fooTest',httpOnly:true,secure:true},'foo=fooTest; Secure; HttpOnly'],
  [{name:'foo',value:'fooTest',maxAge:1502442248},'foo=fooTest; Max-Age=1502442248'],
  [{domain:'.httpbin.org',expires:1502442248,hostOnly:false,httpOnly:false,name:'foo',path:'/',secure:false,session:false,value:'fooTest'},'foo=fooTest; Expires=1502442248; Domain=.httpbin.org; Path=/'],
];
for (const [definition,expected] of fixtures) assert.equal(sdk.Cookie.stringify(new sdk.Cookie(definition)),expected);
console.log('2 util nodeIt, exact 118 dynamic key set and 14 dynamic declaration contracts, 5 Cookie.stringify reference witnesses verified');
// Check the published ledger counts and explicit overlay without implying
// that the prior per-row classifications are recoverable.
const root=path.resolve(__dirname,'../..');
const records=fs.readFileSync(path.join(root,'docs/audit/t1-source-declarations.csv'),'utf8').trim().split('\n').slice(1).map(line=>line.split(','));
assert.equal(records.length,1222);
const ids=new Set(records.map(r=>r[0]+':'+r[1]));
assert.equal(ids.size,1222);
const perFile=new Map();
for(const [file] of records) perFile.set(file,(perFile.get(file)??0)+1);
const matrix=fs.readFileSync(path.join(root,'docs/compliance.md'),'utf8');
const table=[...matrix.matchAll(/^\| ([\w-]+\.test\.js) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \|$/gm)];
assert.equal(table.length,37);
const totals=[0,0,0,0,0];
for(const [,file,n,m,d,o,s] of table) {
  const values=[n,m,d,o,s].map(Number);
  assert.equal(perFile.get(file),values[0],file);
  assert.equal(values.slice(1).reduce((a,b)=>a+b,0),values[0],file);
  values.forEach((v,i)=>totals[i]+=v);
}
assert.deepEqual(totals,[1222,1006,203,11,2]);
assert.ok(matrix.includes('| **Total** | **1,222** | **1,006** | **203** | **11** | **2** |'));
const overlay=fs.readFileSync(path.join(root,'docs/audit/t1-verified-overlay.csv'),'utf8').trim().split('\n').slice(1).map(line=>line.split(','));
assert.equal(overlay.length,21);
for(const [file,line,status,evidence] of overlay) {
  assert.ok(ids.has(file+':'+line),file+':'+line);
  assert.ok(['MIGRATED','DIFFERENT','VERIFIED'].includes(status));
  const [mbt,test]=evidence.split(':');
  assert.ok(fs.readFileSync(path.join(root,mbt),'utf8').includes('test "'+test+'"'),evidence);
}
console.log('All 37 per-file totals and 21 explicit overlay references validated');
