// Reproduce the complete English-language tables from @faker-js/faker 5.5.3.
// Usage: node .github/scripts/generate-faker-locale.cjs /path/to/unpacked/faker
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(process.argv[2]);
const meta = require(path.join(root, 'package.json'));
if (meta.name !== '@faker-js/faker' || meta.version !== '5.5.3') throw Error('Expected @faker-js/faker 5.5.3');
const defs = require(path.join(root, 'locale/en')).definitions;
const mappings = {
  first_name: ['name', 'first_name'], male_first_name: ['name', 'male_first_name'], female_first_name: ['name', 'female_first_name'], last_name: ['name', 'last_name'], name_prefix: ['name', 'prefix'], name_suffix: ['name', 'suffix'], job_descriptor: ['name','title','descriptor'], job_area: ['name','title','level'], job_type: ['name','title','job'], city_prefix: ['address','city_prefix'], city_suffix: ['address','city_suffix'], city_name: ['address','city_name'], street_suffix: ['address','street_suffix'], country: ['address','country'], country_code: ['address','country_code'], free_email: ['internet','free_email'], example_email: ['internet','example_email'], domain_suffix: ['internet','domain_suffix'],
  abbreviation: ["hacker","abbreviation"],
  adjective: ["hacker","adjective"],
  noun: ["hacker","noun"],
  verb: ["hacker","verb"],
  ingverb: ["hacker","ingverb"],
  color: ["commerce","color"],
  department: ["commerce","department"],
  product_adjective: ["commerce","product_name","adjective"],
  product_material: ["commerce","product_name","material"],
  product: ["commerce","product_name","product"],
  company_suffix: ["company","suffix"],
  catch_phrase_adjective: ["company","adjective"],
  catch_phrase_descriptor: ["company","descriptor"],
  catch_phrase_noun: ["company","noun"],
  bs_adjective: ["company","bs_adjective"],
  bs_buzz: ["company","bs_verb"],
  bs_noun: ["company","bs_noun"],
  database_column: ["database","column"],
  database_type: ["database","type"],
  database_collation: ["database","collation"],
  database_engine: ["database","engine"],
  month: ["date","month","wide"],
  weekday: ["date","weekday","wide"],
  transaction_type: ["finance","transaction_type"],
  lorem_word: ["lorem","words"],
  hacker_phrase: ["hacker","phrase"],
  county: ["address","county"],
  state: ["address","state"]
};
// Retain source order and duplicates, which affect selection probabilities.
let out = '// Generated from @faker-js/faker 5.5.3 English locale definitions.\n// MIT license: LICENSE-faker. Regenerate with .github/scripts/generate-faker-locale.cjs, then moon fmt.\n\n';
const currency = Object.entries(defs.finance.currency);
const mimeTypes = defs.system.mimeTypes;
const mimeKeys = Object.keys(mimeTypes);
const commonMimeTypes = ['application/pdf', 'audio/mpeg', 'audio/wav', 'image/png', 'image/jpeg', 'image/gif', 'video/mp4', 'video/mpeg', 'text/html'];
const iban = require(path.join(root,'lib/iban'));
const uaSource = fs.readFileSync(path.join(root,'vendor/user-agent.js'),'utf8');
const lang = uaSource.match(/function randomLang\(\) \{\s*return rnd\(\[([\s\S]*?)\]\);/);
if (!lang) throw Error('Missing pinned UA language list');
const uaLanguages = [...lang[1].matchAll(/'([A-Z]{2})'/g)].map(x=>x[1]);
const derived = {
  iban_alpha: iban.alpha,
  iban_pattern10: iban.pattern10,
  iban_pattern100: iban.pattern100,
  bic_countries: iban.iso3166,
  ua_languages: uaLanguages,
  mime_type: mimeKeys,
  file_type: [...new Set(mimeKeys.map(k=>k.split('/')[0]))],
  file_ext: [...new Set(Object.values(mimeTypes).flatMap(v=>v.extensions || []))],
  ...Object.fromEntries(commonMimeTypes.map((k,i)=>['common_ext_'+i, mimeTypes[k].extensions])),

  currency_code: currency.map(([,v])=>v.code),
  currency_name: currency.map(([k])=>k),
  currency_symbol: currency.map(([,v])=>v.symbol).filter(Boolean),
  currency_symbol_all: currency.map(([,v])=>v.symbol || ""),
  bank_account_name: defs.finance.account_type.map(x=>x+' Account')
};
const tables = {...Object.fromEntries(Object.entries(mappings).map(([k,p])=>[k,p.reduce((v,k)=>v[k],defs)])), ...derived};
for (const [name, list] of Object.entries(tables)) {
  if (!Array.isArray(list) || list.some(x => typeof x !== 'string')) throw Error(`Invalid ${name}`);
  out += `///|\nfn faker_locale_${name}() -> Array[String] {\n  [\n${list.map(x=>'    '+JSON.stringify(x)+',').join('\n')}\n  ]\n}\n\n`;
}
out += '///|\nfn faker_iban_formats() -> Array[(String, Array[(String, Int)])] {\n  [\n' + iban.formats.map(f => '    (' + JSON.stringify(f.country) + ', [' + f.bban.map(b => '(' + JSON.stringify(b.type) + ', ' + b.count + ')').join(', ') + ']),').join('\n') + '\n  ]\n}\n';
fs.writeFileSync(path.join(__dirname,'../../src/property/dynamic_faker_locale_data.mbt'), out);
