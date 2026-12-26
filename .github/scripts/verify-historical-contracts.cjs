// Confirm the six old conflicting assertions against the fixed reference.
// Usage: node .github/scripts/verify-historical-contracts.cjs /path/to/postman-collection
const assert=require('node:assert/strict'),path=require('node:path');
const dir=path.resolve(process.argv[2]),p=require(dir);
assert.equal(require(path.join(dir,'package.json')).version,'5.3.1');
const body=new p.RequestBody({mode:'urlencoded',urlencoded:''});
assert.equal(body.urlencoded.count(),0);
const headers=p.Header.parse('X-Long: first\r\n second\r\n\tthird\r\n: no-key\r\nBad Key: value\r\nNoColon\r\nX-Empty:   \r\n');
assert.equal(headers[0].value,'first');
const cert=JSON.parse(JSON.stringify(new p.Certificate({id:'c'}).toJSON()));
for(const k of ['key','cert','pfx'])assert.deepEqual(cert[k],{});
const script=new p.Script({id:'s',exec:'old script'});
script.update('new script');
script.update({src:'https://example.test/script.js'});
assert.deepEqual(script.exec,['new script']);
assert.equal(script.isEmpty(),false);
const vars=new p.VariableList(null,[{key:'somevar',value:'value'}]);
assert.match(vars.replace('{{$randomInt}}/{{$guid}}'),/^\d+\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i);
assert.match(vars.replace('{{$guid}} {{$timestamp}} {{somevar}}'),/^[0-9a-f-]{36} \d+ value$/i);
console.log('All six historical conflict witnesses match fixed upstream 5.3.1');
