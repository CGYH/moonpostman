// Independent pinned SDK direct path and URL matching comparison.
// Usage: node .github/scripts/compare-sdk-url-pattern.cjs /path/to/postman-collection [target] [report.json]
const fs=require('node:fs'),path=require('node:path'),cp=require('node:child_process'),assert=require('node:assert/strict');
const upstream=path.resolve(process.argv[2]),sdk=require(upstream),target=process.argv[3]||'js';
assert.equal(cp.execFileSync('git',['-C',upstream,'rev-parse','HEAD'],{encoding:'utf8'}).trim(),'42072b6c56ea9dc1c13406e974673151e8daa0b5');
function words(alphabet,n){let layer=[''],all=[''];for(let i=0;i<n;i++){layer=layer.flatMap(s=>alphabet.map(c=>s+c));all.push(...layer);}return all;}
const patterns=words(['a','b','*','?'],5).map(s=>'https://example.com/'+s);
patterns.push(...['/x.+[a]$','/a*.*','/a*\\*','/a*?*','/a💩*','/a💩*b*','/a\n','/a\r','/a\u2028','/a\u2029','/a*{x}*','/a*+*','/a*|*'].map(p=>'https://example.com'+p));
const texts=words(['a','b','/'],4).map(s=>'/'+s);
texts.push('/a\n','/a\r','/a\u2028','/a\u2029','/a💩b','/a💩','/a.','/a.x','/x.+[a]$','/a{xxx}');
const urlPatterns=['https://example.com/*','http+http://example.com/*','*+https://example.com/*','http+*://example.com/*','ftp+http://*.example.com:*/*','https://a:b:22/*','https://[::1]/*','https://example.com:/*','https://example.com:443/*','https://example.com:0/*','https://example.com/a**b','https://example.com/*a*b','https://example.com/a?','https://example.com/a\n','<all_urls>','file://*/*','*://*:*/*','https://*foo/*','https://*.example.com/*','https://example.com:003/*','https://example.com'];
const urls=['https://example.com/','https://example.com/xyzb','https://example.com/aZZb','https://example.com/ax','https://example.com:443/','https://example.com:0/','https://example.com:003/','https://example.com:/','https://example.com:80/','http://example.com/','http://www.example.com/','ftp://foo.example.com:21/','file:///abc','https://badexample.com/','https://a:b:22/x','https://[::1]/x','https://example.com/a\n','example.com','https://example.com/a?x=y','https://example.com/a#x'];
function ref(p,values,method){
  let pattern;
  try{pattern=new sdk.UrlMatchPattern(p);}catch(e){return values.map(()=>e instanceof SyntaxError?'S':'E').join('');}
  return values.map(t=>{try{return pattern[method](t)?'1':'0';}catch{return 'E';}}).join('');
}
const expected=[...patterns.map(p=>ref(p,texts,'testPath')),...urlPatterns.map(p=>ref(p,urls,'test'))];
const repo=path.resolve(__dirname,'../..'),tmp=fs.mkdtempSync(path.join(repo,'examples','sdk_pattern_probe_'));
let result;const quote=s=>JSON.stringify(s).replace(/[\u007f-\ud7ff\ue000-\uffff]/g,c=>'\\u{'+c.charCodeAt(0).toString(16)+'}');
try {
  fs.writeFileSync(path.join(tmp,'moon.pkg'),'import { "CGYH/moonpostman/src/request" }\npkgtype(kind:"executable")\n');
  fs.writeFileSync(path.join(tmp,'main.mbt'),`fn main {
    let patterns = [${patterns.map(quote).join(',')}]
    let texts = [${texts.map(quote).join(',')}]
    let url_patterns = [${urlPatterns.map(quote).join(',')}]
    let urls = [${urls.map(quote).join(',')}]
    for n,p in patterns {
      let pattern = @request.UrlMatchPattern::from_text(p)
      let row = StringBuilder(capacity=texts.length())
      let old = StringBuilder(capacity=texts.length())
      for t in texts {
        let out = try { if pattern.test_sdk_path(t) { "1" } else { "0" } } catch {
          @request.SdkUrlPatternError::InvalidRegexp => "S"
          _ => "E"
        }
        row.write_string(out)
        old.write_string(if pattern.test_path(t) {"1"} else {"0"})
      }
      println(n.to_string()+"|"+row.to_string()+"|"+old.to_string())
    }
    for n,p in url_patterns {
      let pattern = @request.UrlMatchPattern::from_text(p)
      let row = StringBuilder(capacity=urls.length())
      let old = StringBuilder(capacity=urls.length())
      for t in urls {
        let out = try { if pattern.matches_sdk_url(t) { "1" } else { "0" } } catch {
          @request.SdkUrlPatternError::InvalidRegexp => "S"
          _ => "E"
        }
        row.write_string(out)
        old.write_string(if pattern.matches_url(t) {"1"} else {"0"})
      }
      println((n+patterns.length()).to_string()+"|"+row.to_string()+"|"+old.to_string())
    }
  }`);
  result=cp.spawnSync('moon',['run',path.relative(repo,tmp),'--target',target],{cwd:repo,encoding:'utf8',timeout:120000,maxBuffer:8*1024*1024});
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
if(result.error||result.status!==0)throw Error(result.error||result.stderr);
let total=0,legacy=0,newDiff=0,syntaxErrors=0;const seen=new Set(),diffs=[];
for(const line of result.stdout.split('\n')){
  const m=line.match(/^(\d+)\|([01ES]+)\|([01]+)$/);if(!m)continue;
  const n=+m[1];assert.ok(!seen.has(n));seen.add(n);
  const e=expected[n];assert.equal(m[2].length,e.length);assert.equal(m[3].length,e.length);
  for(let i=0;i<e.length;i++){
    total++;if(e[i]==='S')syntaxErrors++;
    if(m[3][i]!==e[i])legacy++;
    if(m[2][i]!==e[i]){newDiff++;diffs.push({pattern:n<patterns.length?patterns[n]:urlPatterns[n-patterns.length],input:n<patterns.length?texts[i]:urls[i],expected:e[i],actual:m[2][i]});}
  }
}
assert.equal(seen.size,expected.length);
const summary={target,patterns:patterns.length,pathInputs:texts.length,urlPatterns:urlPatterns.length,urlInputs:urls.length,total,syntaxErrors,legacyDifferences:legacy,strictDifferences:newDiff};
console.log(JSON.stringify(summary));
if(process.argv[4])fs.writeFileSync(path.resolve(process.argv[4]),JSON.stringify({summary,diffs},null,2));
if(newDiff){console.log(JSON.stringify(diffs.slice(0,20)));process.exitCode=1;}
// Reference witnesses for strict downstream consumer regression.
const cert={id:'c',matches:['https://example.com/*a*b']};
const proxy={id:'p',host:'proxy.example',match:'https://example.com/*',bypass:['https://example.com/*a*b']};
for(const [url,c,p] of [['https://example.com/xyzb',true,false],['https://example.com/xyzc',false,true],['http://example.com/xyzb',false,false]]) {
  assert.equal(new sdk.Certificate(cert).canApplyTo(url),c);
  assert.equal(Boolean(new sdk.CertificateList(null,[cert]).resolveOne(url)),c);
  assert.equal(new sdk.ProxyConfig(proxy).test(url),p);
  assert.equal(Boolean(new sdk.ProxyConfigList(null,[proxy]).resolve(url)),p);
}
