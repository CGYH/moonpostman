// Reproducible R2 comparison against iconv-lite 0.6.3.
// Usage: node .github/scripts/compare-iconv.cjs /path/to/iconv-lite [target] [mismatch.json]
// iconv-lite and its dependency safer-buffer must already be installed.
// The temporary executable only exercises the public decoder and is removed.
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const iconvPath = path.resolve(process.argv[2]);
const iconv = require(iconvPath);
if (require(path.join(iconvPath, 'package.json')).version !== '0.6.3') {
  throw new Error('Expected iconv-lite 0.6.3');
}
iconv.encodingExists('utf8');
const labels = Object.keys(iconv.encodings).filter(k => !k.startsWith('_'));
const cases = [
  ['ascii', Buffer.from('ABC xyz 123')],
  ['utf8', Buffer.from('中文日本語 العربية Русский é😀')],
  ['allbytes', Buffer.from(Array.from({ length: 256 }, (_, i) => i))],
  ['invalid', Buffer.from('80ffc0afe282a1c0f09f80', 'hex')],
  ['utf8bom', Buffer.from('efbbbf41', 'hex')],
  ['utf16bom', Buffer.from('fffe4100', 'hex')],
  ['utf16be-bom', Buffer.from('feff0041', 'hex')],
  ['utf16le-truncated', Buffer.from('410042', 'hex')],
  ['utf16be-truncated', Buffer.from('004142', 'hex')],
  ['utf32le-bom', Buffer.from('fffe000041000000', 'hex')],
  ['utf32be-bom', Buffer.from('0000feff00000041', 'hex')],
  ['utf32le-no-bom', Buffer.from('4100000000f60100', 'hex')],
  ['utf32be-no-bom', Buffer.from('000000410001f600', 'hex')],
  ['utf32-truncated', Buffer.from('4100000062', 'hex')],
  ['utf7', Buffer.from('+ZeVnLIqe- &ZeVnLIqe- +-&-')],
  ['mixed', Buffer.from('007f819f80feff414081303081', 'hex')]
];
const target = process.argv[3] || 'js';
if (!['js', 'native', 'wasm', 'wasm-gc'].includes(target)) throw Error('Invalid target');
const repo = path.resolve(__dirname, '../..');
const temp = fs.mkdtempSync(path.join(repo, 'examples', 'r2_probe_'));
let result;
try {
  fs.writeFileSync(path.join(temp, 'moon.pkg'), 'import { "CGYH/moonpostman/src/request" }\npkgtype(kind: "executable")\n');
  fs.writeFileSync(path.join(temp, 'main.mbt'),
    'fn main {\n let labels = [' + labels.map(JSON.stringify).join(',') + ']\n' +
    'let cases : Array[Array[Int]] = [' + cases.map(([, b]) => '[' + [...b].join(',') + ']').join(',') + ']\n' +
    'for i, label in labels { for j, bytes in cases {\n' +
    'let out = @request.decode_response_bytes(bytes, Some(label))\n' +
    'let units : Array[String] = []\n' +
    'for n in 0..<out.length() { units.push(out.get(n).unwrap().to_int().to_string()) }\n' +
    'println(i.to_string() + "|" + j.to_string() + "|" + units.join(","))\n } } }\n');
  result = spawnSync('moon', ['run', path.relative(repo, temp), '--target', target], {
    cwd: repo, encoding: 'utf8', maxBuffer: 32 * 1024 * 1024
  });
} finally {
  fs.rmSync(temp, { recursive: true, force: true });
}
if (result.error || result.status !== 0) throw Error(result.error || result.stderr);
const mismatches = [], observed = new Set();
for (const line of result.stdout.split('\n')) {
  const m = line.match(/^(\d+)\|(\d+)\|(.*)$/);
  if (!m) continue;
  const i = +m[1], j = +m[2];
  if (!labels[i] || !cases[j] || observed.has(i + ':' + j)) throw Error('Invalid/duplicate probe row');
  observed.add(i + ':' + j);
  const [name, b] = cases[j];
  const actual = m[3] ? m[3].split(',').map(Number) : [];
  const s = iconv.decode(b, labels[i]);
  const expected = Array.from({ length: s.length }, (_, k) => s.charCodeAt(k));
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    mismatches.push({ label: labels[i], name, bytes: [...b], expected, actual });
  }
}
const total = labels.length * cases.length;
if (observed.size !== total) throw Error('Incomplete probe: ' + observed.size + '/' + total);
if (process.argv[4]) fs.writeFileSync(path.resolve(process.argv[4]), JSON.stringify(mismatches, null, 2));
console.log(JSON.stringify({
  target, labels: labels.length, vectors: cases.length, total,
  mismatchCount: mismatches.length, mismatchLabels: new Set(mismatches.map(m => m.label)).size
}, null, 2));
