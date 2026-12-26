// Independent reference for the ordinary path and URL cases used in
// src/request/url_performance_test.mbt. No unbounded regex stress runs.
// Usage: node .github/scripts/verify-url-performance-contracts.cjs path/to/postman-collection
const assert = require('node:assert/strict'), path = require('node:path');
const dir = path.resolve(process.argv[2]), sdk = require(dir);
assert.equal(require(path.join(dir,'package.json')).version, '5.3.1');
const cases = [
  ['/foo?bar*','/fooabar/baz',true], ['/foo?bar*','/foo/baz',false],
  ['/a*b','/ab',true], ['/a*b','/a/b',true], ['/a*b','/axxc',false],
  ['/*a?b','/xaab',true], ['/*a?b','/xab',false],
  ['/*.json','/x.json',true], ['/*.json','/x-json',false],
  ['/a?b','/a💩b',false], ['/a??b','/a💩b',true],
];
for (const [pattern, value, expected] of cases) {
  assert.equal(new sdk.UrlMatchPattern('https://example.com'+pattern).testPath(value),expected);
}
const raw = 'https://{{user}}:{{pa:ss}}@{{host.name}}:{{port}}/{{a/b}}/:id?{{k&k}}={{v=v}}#{{h#h}}';
const url = new sdk.Url(raw);
assert.equal(url.toString(),raw);
assert.deepEqual(JSON.parse(JSON.stringify(url.toJSON())),{
  auth:{user:'{{user}}',password:'{{pa:ss}}'}, protocol:'https',port:'{{port}}',
  path:['{{a/b}}',':id'],hash:'{{h#h}}',host:['{{host.name}}'],
  query:[{key:'{{k&k}}',value:'{{v=v}}'}], variable:[{type:'any',key:'id'}],
});
// Preserve the port's pre-existing full glob behavior; the fixed JS SDK
// replaces only its first '*' and can throw for a subsequent malformed regex.
assert.throws(()=>new sdk.UrlMatchPattern('https://example.com/a**b'), SyntaxError);
assert.equal(new sdk.UrlMatchPattern('https://example.com/*a*b').testPath('/xyzb'),true);
console.log('11 ordinary glob and 1 URL witnesses match SDK 5.3.1; 2 multi-star divergences confirmed');
