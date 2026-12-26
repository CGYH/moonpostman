# T4 R2 character-decoding repair evidence

Reference: Postman Collection 5.3.1, commit
`42072b6c56ea9dc1c13406e974673151e8daa0b5`, uses iconv-lite 0.6.3 in
`lib/util.js` for recognized Buffer encodings. The independent harness
`.github/scripts/compare-iconv.cjs` compares the public MoonPostman
`decode_response_bytes` output at the UTF-16 code-unit level (including
unpaired surrogates). It enumerates 412 public iconv table keys and 16
byte vectors (ASCII, mixed UTF-8, every byte, malformed/truncated sequences
and BOM/endian variants). This is a new 6,592-case corpus, **not** a replay
of the original T4 2,478 cases.

| Revision | Cases | Mismatches | Labels with mismatches |
| --- | ---: | ---: | ---: |
| 4865347 (before R2 UTF repair) | 6,592 | 311 | 60 |
| R2 UTF / binary repair (this change) | 6,592 | 234 | 48 |

All four backends (JS, Native, Wasm and Wasm-GC) produce the same 234
remaining mismatches, with identical mismatch JSON SHA-256
`f5b6ad0e516b2021d747e403d80d0dfca2408d77d61b4f88b700ac3f22f93f39`.

The first repair fixes UTF-16 and UTF-32 endian detection, dropped partial
end units, raw surrogate preservation, CESU-8 legacy decoding, and the
binary alias. The 91 independently generated regression fixtures include
all 77 differences eliminated from this corpus and extra edge cases.
Remaining mismatches are in the eight iconv multibyte codec families
(Shift_JIS, CP936, GBK, GB18030, CP949, CP950, Big5-HKSCS, EUC-JP);
the reference tables and invalid-byte replay semantics differ from WHATWG.
They must be repaired and independently tested before R2 can pass.

Reproduction with a local unpacked iconv-lite 0.6.3 and its dependency
safer-buffer:

```sh
node .github/scripts/compare-iconv.cjs /path/to/iconv-lite js r2-mismatches.json
```

The optional mismatch report contains every differing code unit and the
original bytes. The harness checks that all expected rows were emitted.
