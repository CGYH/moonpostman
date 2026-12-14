# Acceptance record

Neutral, reproducible record of what has been verified in this repository.
Numbers and commands below were produced by the runs described, not estimated.

## Toolchain

```
moon 0.1.20261126 (ccd306a 2026-11-26) ~\.moon\bin\moon.exe
moonc v1.0.0-rc1+3c0520448 (2026-11-26) ~\.moon\bin\moonc.exe
moonrun 0.1.20261126 (ccd306a 2026-11-26) ~\.moon\bin\moonrun.exe
```

Recorded on 2026-12-13, Windows, before the acceptance run.

## Stage 0 — package baseline

Scope of this stage: module metadata, deterministic JSON encoding, Unicode
helpers and their contract tests. The object model is not part of it.

Every command below was run from the repository root with an empty `_build/`
directory beforehand, in the listed order.

| # | Command | Exit code | Observed output |
| --- | --- | --- | --- |
| 1 | `moon version --all` | 0 | `moon`, `moonc`, `moonrun` versions above |
| 2 | `moonc -v` | 0 | `v1.0.0-rc1+3c0520448 (2026-11-26)` |
| 3 | `moon update` | 0 | `Registry index updated successfully` / `Symbols updated successfully` |
| 4 | `moon fmt --check` | 0 | `Finished. moon: ran 8 tasks, now up to date` |
| 5 | `moon check --target all --deny-warn` | 0 | `Finished. moon: ran 9 tasks, now up to date` |
| 6 | `moon build --target wasm --deny-warn` | 0 | `Finished. moon: ran 1 task, now up to date` |
| 7 | `moon check --target wasm --deny-warn` | 0 | `Finished. moon: no work to do` |
| 8 | `moon test --target wasm --deny-warn` | 0 | `Total tests: 17, passed: 17, failed: 0.` |
| 9 | `moon build --target wasm-gc --deny-warn` | 0 | `Finished. moon: ran 1 task, now up to date` |
| 10 | `moon check --target wasm-gc --deny-warn` | 0 | `Finished. moon: no work to do` |
| 11 | `moon test --target wasm-gc --deny-warn` | 0 | `Total tests: 17, passed: 17, failed: 0.` |
| 12 | `moon build --target js --deny-warn` | 0 | `Finished. moon: ran 1 task, now up to date` |
| 13 | `moon check --target js --deny-warn` | 0 | `Finished. moon: no work to do` |
| 14 | `moon test --target js --deny-warn` | 0 | `Total tests: 17, passed: 17, failed: 0.` |
| 15 | `moon build --target native --deny-warn` | 0 | `Finished. moon: ran 1 task, now up to date` |
| 16 | `moon check --target native --deny-warn` | 0 | `Finished. moon: no work to do` |
| 17 | `moon test --target native --deny-warn` | 0 | `Total tests: 17, passed: 17, failed: 0.` |

Steps 7, 10, 13 and 16 report `no work to do` because `moon check --target all`
in step 5 already checked all four backends; these are cache hits on the same
inputs, not skipped checks. Every `test` step executes compiled test binaries.

The native run links the C runtime shipped with the toolchain and builds the
test libraries `src.internal_test.lib` and `src.blackbox_test.lib`.

## Test inventory

| File | Tests | Contract covered |
| --- | --- | --- |
| `src/metadata_test.mbt` | 2 | schema URL and format version stay consistent |
| `src/text_test.mbt` | 5 | Unicode code point counting, ASCII detection |
| `src/json_canonical_test.mbt` | 10 | key ordering, nesting, scalars, escaping, repeatability, parse round trip |
| **Total** | **17** | |

## Determinism

`canonical_json` emits object members in ascending code-unit order, so the same
value always encodes to the same bytes regardless of insertion order.
`src/json_canonical_test.mbt` encodes one document 50 times and asserts the
text is unchanged, and re-encodes a parsed document to the same text.

## Not covered by this record

- the Collection, ItemGroup, Variable and auth object models;
- migration of the reference implementation's unit tests and fixtures;
- continuous integration;
- publication to a package registry, and installation from it.

These are later stages; this record must not be read as covering them.
