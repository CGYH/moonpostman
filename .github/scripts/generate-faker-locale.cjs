// Reproduce the complete English-language tables from @faker-js/faker 5.5.3.
// Usage: node .github/scripts/generate-faker-locale.cjs /path/to/unpacked/faker
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(process.argv[2]);
const meta = require(path.join(root, 'package.json'));
if (meta.name !== '@faker-js/faker' || meta.version !== '5.5.3') throw Error('Expected @faker-js/faker 5.5.3');
const defs = require(path.join(root, 'locale/en')).definitions;
const mappings = {
  first_name: ['name', 'first_name'], male_first_name: ['name', 'male_first_name'], female_first_name: ['name', 'female_first_name'], last_name: ['name', 'last_name'], name_prefix: ['name', 'prefix'], name_suffix: ['name', 'suffix'], job_descriptor: ['name','title','descriptor'], job_area: ['name','title','level'], job_type: ['name','title','job'], city_prefix: ['address','city_prefix'], city_suffix: ['address','city_suffix'], city_name: ['address','city_name'], street_suffix: ['address','street_suffix'], country: ['address','country'], country_code: ['address','country_code'], free_email: ['internet','free_email'], example_email: ['internet','example_email'], domain_suffix: ['internet','domain_suffix']
};
// Retain source order and duplicates, which affect selection probabilities.
let out = '// Generated from @faker-js/faker 5.5.3 English locale definitions.\n// MIT license: LICENSE-faker. Regenerate with .github/scripts/generate-faker-locale.cjs, then moon fmt.\n\n';
for (const [name, keys] of Object.entries(mappings)) {
  const list = keys.reduce((v,k) => v[k], defs);
  if (!Array.isArray(list) || list.some(x => typeof x !== 'string')) throw Error(`Invalid ${name}`);
  out += `///|\nfn faker_locale_${name}() -> Array[String] {\n  [\n${list.map(x=>'    '+JSON.stringify(x)+',').join('\n')}\n  ]\n}\n\n`;
}
fs.writeFileSync(path.join(__dirname,'../../src/property/dynamic_faker_locale_data.mbt'), out);
