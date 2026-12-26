// Reproduce the complete iconv-lite 0.6.3 DBCS decoding tries (MIT).
// Usage: node .github/scripts/generate-iconv-dbcs.cjs /path/to/iconv-lite
const fs = require('node:fs');
const path = require('node:path');
const dir = path.resolve(process.argv[2]);
const iconv = require(dir);
if (require(path.join(dir, 'package.json')).version !== '0.6.3')
  throw Error('Expected iconv-lite 0.6.3');
iconv.encodingExists('utf8');
const codecs = ['shiftjis', 'cp936', 'gbk', 'gb18030', 'cp949', 'cp950', 'big5hkscs', 'eucjp'];
const rows = [], dedup = new Map(), tries = [], sequences = [];
for (const name of codecs) {
  const codec = iconv.getCodec(name);
  tries.push(codec.decodeTables.map(row => {
    if (row.length !== 256) throw Error('Invalid node length');
    const packed = Buffer.alloc(256 * 3);
    row.forEach((v, i) => {
      if (!Number.isInteger(v) || v < -2048 || v > 0x10ffff) throw Error('Invalid table value');
      packed.writeUIntBE(v + 2048, i * 3, 3);
    });
    const key = packed.toString('base64');
    if (!dedup.has(key)) { dedup.set(key, rows.length); rows.push(key); }
    return dedup.get(key);
  }));
  sequences.push(codec.decodeTableSeq);
}
const aliases = Object.keys(iconv.encodings).filter(k => !k.startsWith('_'))
  .map(k => [k, codecs.indexOf(iconv.getCodec(k).encodingName)])
  .filter(([, i]) => i >= 0).sort((a,b)=>a[0].localeCompare(b[0], 'en'));
const gb = iconv.getCodec('gb18030').gb18030;
const arr = a => '[' + a.join(',') + ']';
const out = [
  '// Generated from iconv-lite 0.6.3 (MIT); see LICENSE-iconv-lite.',
  '// Each base64 quartet is a 24-bit integer biased by 2048. Identical',
  '// trie nodes share a row; node references remain local to each codec.',
  '///|\npub fn iconv_dbcs_index(key : String) -> Int32? {\n match key {',
  ...aliases.map(([k,i]) => '  '+JSON.stringify(k)+' => Some('+i+')'),
  '  _ => None\n }\n}',
  '///|\nlet iconv_dbcs_rows : Array[String] = [',
  ...rows.map(row=>'  '+JSON.stringify(row)+','),
  ']',
  '///|\nlet iconv_dbcs_tries : Array[Array[Int32]] = [',
  ...tries.map(t=>arr(t)+','),
  ']',
  '///|\nlet iconv_dbcs_sequences : Array[Array[Array[Int32]]] = [',
  ...sequences.map(seq=>'['+seq.map(arr).join(',')+'],'),
  ']',
  '///|\nlet iconv_gb_pointers : Array[Int32] = '+arr(gb.gbChars),
  '///|\nlet iconv_gb_scalars : Array[Int32] = '+arr(gb.uChars),
].join('\n') + '\n';
fs.writeFileSync(path.join(__dirname, '../../src/internal_encoding/gen_iconv_dbcs.mbt'), out);
console.log(JSON.stringify({ codecs: codecs.length, aliases: aliases.length, nodes: tries.reduce((n,t)=>n+t.length,0), uniqueNodes: rows.length, sourceBytes: out.length }));
