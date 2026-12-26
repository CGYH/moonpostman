# T4 R3: response file signature / filename parity

Reference: Postman Collection 5.3.1, commit
`42072b6c56ea9dc1c13406e974673151e8daa0b5`, calls
`lib/content-info/index.js` with file-type 3.9.0, mime 3.0.0 and
mime-format 2.0.2. Its file signature input is `response.stream ||
response.body`. Detection uses the object's numeric indices and length;
raw JS arrays and array-like objects are therefore eligible, but an
ArrayBuffer has only byteLength and no numeric indices.

The old MoonBit implementation only sniffed normalized byte streams,
ignoring raw JSON arrays and array-like objects and incorrectly detecting
types for raw ArrayBuffer. The MPEG predicate also omitted 0x0b, whose
base-16 representation begins with "b" just like 0xb0..0xbf.

This repair keeps the original stream representation intact while applying
the reference signature rule ordering at the content-info boundary. It
preserves strict numeric equality on array and object indices, including
absent slots, fractional values, strings and out-of-range numbers. A
Content-Type header still overrides sniffing. It does not change
ArrayBuffer text/byte access or serialized stream representations.

## Independent verification

`.github/scripts/compare-file-signatures.cjs` parses all 58 pinned
file-type signature expressions, creates 1,334 distinct representative
vectors (valid alternatives, padding, truncated prefixes and single-byte
mutations), and compares every content-info field for seven representations:
Buffer JSON, Base64 JSON, stream array, body array, indexed object,
ArrayBuffer, and body string.

There are 9,338 possible rows, of which five cause a throw in upstream
(e.g. truncated MPEG marker 00 00 01). The total MoonBit API intentionally
keeps its safe text/plain fallback instead of throwing; no equivalence
claim is made for the five throwing rows. The remaining 9,333 rows are
compared with the actual upstream content-info function.

| Input representation | Before (691c745, JS) | After |
| --- | ---: | ---: |
| Buffer JSON | 2 | 0 |
| Base64 JSON | 2 | 0 |
| Stream array | 353 | 0 |
| Body array | 353 | 0 |
| Indexed object | 353 | 0 |
| ArrayBuffer | 351 | 0 |
| Body string | 0 | 0 |
| Total | 1,414 | 0 |

The independent corpus is not the original T4 25-case fixture set.
The new regression covers 238 counterexamples plus strict indexed
predicate and header precedence cases, including the safe truncated
MPEG boundary. Existing regression tests are retained.

Reproduction with pinned dependencies installed in the upstream checkout:

```sh
node .github/scripts/compare-file-signatures.cjs /path/to/postman-collection js r3-mismatches.json
```

The harness reports discrepancies and rejects incomplete or duplicate
comparison rows. It currently targets no-header signature detection;
it is not a general proof for every possible Content-Type or
Content-Disposition string.

All four targets (JS, Native, Wasm and Wasm-GC) report 0/9,333
differences and pass 406/406 strict regression tests, strict builds,
collection example execution, all-target checks and format checks.
