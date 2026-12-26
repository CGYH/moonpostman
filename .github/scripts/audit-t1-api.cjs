// Runtime own-method inventory on the pinned SDK and generated MoonBit signatures.
// Usage: node .github/scripts/audit-t1-api.cjs /path/to/postman-collection [output.csv]
// This is a discovery ledger, not a semantic compatibility score.
const fs = require('node:fs'), path = require('node:path'), cp = require('node:child_process');
const assert = require('node:assert/strict');
const dir = path.resolve(process.argv[2]), sdk = require(dir);
assert.equal(cp.execFileSync('git',['-C',dir,'rev-parse','HEAD'],{encoding:'utf8'}).trim(),
  '42072b6c56ea9dc1c13406e974673151e8daa0b5');
const root = path.resolve(__dirname,'../..');
const pkgs=['property','request','variable'];
const interfaces = new Map();
for (const pkg of pkgs) {
  const file = 'src/'+pkg+'/pkg.generated.mbti';
  const content=fs.readFileSync(path.join(root,file),'utf8');
  for (const line of content.split('\n')) {
    const m=line.match(/^pub fn(?:\[[^\]]*\])? ((?:\w+::)?\w+)\(/);
    if(m) interfaces.set(m[1],{file,signature:line});
  }
}
const snake = s => s.replace(/([A-Z]+)([A-Z][a-z])/g,'$1_$2').replace(/([a-z0-9])([A-Z])/g,'$1_$2').toLowerCase();
const rows=[];
const aliases = {
  'Property::replace_substitutions':'replace_substitutions',
  'Property::replace_substitutions_in':'replace_substitutions_in',
  'PropertyBase::property_is_meta':'property_is_meta',
  'PropertyBase::property_unprefix_meta':'property_unprefix_meta',
  'PropertyList::has':'PropertyList::has_key|PropertyList::has_item|PropertyList::has_value',
  'PropertyList::remove':'PropertyList::remove_key|PropertyList::remove_item|PropertyList::remove_if',
  'ProxyConfig::test':'ProxyConfig::matches_url|ProxyConfig::matches_url_object',
  'RequestAuth::use':'RequestAuth::select|RequestAuth::use_variables',
  'Response::create_from_node':'Response::from_node',
  'Url::get_o_auth1_base_url':'Url::get_oauth1_base_url',
  'Url::parse':'Url::from_text',
  'UrlMatchPattern::test':'UrlMatchPattern::matches_url',
  'UrlMatchPatternList::test':'UrlMatchPatternList::matches_url',
  'VariableList::one_normalized_variable':'VariableList::one_normalized',
  'VariableScope::variables':'VariableScope::values',
};
const deprecated=new Set(['RequestAuth::current','Response::mime','Response::mime_info','Url::get_raw']);
const helper=new Set(['UrlMatchPattern::glob_pattern_to_regexp','UrlMatchPattern::match_absolute_host_pattern','UrlMatchPattern::match_any_host','UrlMatchPattern::match_suffix_host_pattern','Variable::cast_in','Variable::cast_out','VariableScope::apply_mutation']);
const csv = value => '"'+String(value).replaceAll('"','""')+'"';
function record(owner,kind,name) {
  const key=owner+'::'+(kind==='constructor'?'new':snake(name));
  const hit=interfaces.get(key);
  const candidates=aliases[key]?.split('|')??[];
  if(hit) rows.push([owner,kind,name,key,'name-match',hit.file,hit.signature]);
  else if(candidates.length && candidates.every(k=>interfaces.has(k))) {
    const entries=candidates.map(k=>interfaces.get(k));
    rows.push([owner,kind,name,candidates.join('|'),'typed-path-review',entries.map(e=>e.file).join('|'),entries.map(e=>e.signature).join('|')]);
  } else if(kind==='static' && name==='is'+owner) rows.push([owner,kind,name,key,'JS-brand-boundary','','']);
  else if(deprecated.has(key)) rows.push([owner,kind,name,key,'deprecated-throw','','']);
  else if(helper.has(key)) rows.push([owner,kind,name,key,'private-helper-review','','']);
  else rows.push([owner,kind,name,key,'review','','']);
}
for (const [owner,ctor] of Object.entries(sdk).sort(([a],[b])=>a.localeCompare(b))) {
  if(typeof ctor!=='function') continue;
  record(owner,'constructor','constructor');
  for(const [name,desc] of Object.entries(Object.getOwnPropertyDescriptors(ctor.prototype)).sort(([a],[b])=>a.localeCompare(b))) {
    if(name!=='constructor' && !name.startsWith('_') && typeof desc.value==='function') record(owner,'prototype',name);
  }
  for(const [name,desc] of Object.entries(Object.getOwnPropertyDescriptors(ctor)).sort(([a],[b])=>a.localeCompare(b))) {
    if(name!=='super_' && !name.startsWith('_') && typeof desc.value==='function') record(owner,'static',name);
  }
}
if(process.argv[3])fs.writeFileSync(process.argv[3],['owner,kind,upstream,candidate,status,file,signature',...rows.map(row=>row.map(csv).join(','))].join('\n')+'\n');
const counts={};
for(const row of rows)counts[row[4]]=(counts[row[4]]||0)+1;
console.log(JSON.stringify({types:Object.keys(sdk).length,rows:rows.length,counts},null,2));
for(const row of rows.filter(r=>['review','private-helper-review','deprecated-throw'].includes(r[4])))console.log(row.slice(0,5).join(' '));
