# Acceptance record

## Current local candidate — T3 / 2026-12-23

This section records the current local uncommitted candidate, not a registry
release. Sections below beginning with "Stage" or earlier release versions
are historical records of earlier stages/releases and are not reused as
current verification. Where an old historical paragraph says Faker generation
is outside the package, the current section supersedes it.

- Candidate: `public` HEAD `288f14d3b71a4c251dbbaef689b3117993e53f25` plus T1/T3
  working-tree changes, module version `0.1.2`, deterministic tree manifest in
  `work/完整移植方案B/进度/运行记录/T3-01-20261223-130000/out/candidate_manifest.json`.
- Clean snapshot: copy of `public` excluding `_build`/`.git`; all four targets
  run format/check/build/test/example from that snapshot. The observed counts
  and hashes are recorded in the T3 run directory (`out/verification_runs.json`,
  `out/candidate_manifest.json`, `out/package_list.txt`).
- Public compatibility target: `postmanlabs/postman-collection` 5.3.1 at
  `42072b6c56ea9dc1c13406e974673151e8daa0b5`. Current suite has 385 MoonBit
  test blocks per target; the 301/311 figures in historical sections are not
  current counts).
- Dual views: old `to_json` calls are retained; `to_sdk_json` is the strict
  SDK-normalized projection; `to_document_json` preserves document fields
  (extensions, explicit nulls, raw-only body/document metadata). `Collection`
  `to_json` is the normalized view while `to_document_json` preserves root `_`;
  `Request`/`Response` expose both views. `Collection::from_document_json`
  rejects malformed document structures; permissive constructors remain for
  legacy calls.
- Current capability additions: R2 encoding core/413 decoder keys, R3 956 MIME
  keys/58 file signatures, R4 JSON/JSONP errors and reviver, R5 reasons/size/
  timing, R6 seven offline response scenarios, M7 parent traversal/script
  precedence, M8 Version semver/dual views, V2 all 118 dynamic keys
  (Faker 5.5.3 English data with injected clock/random/UUID), V5 substitution
  engine, V6 full-model resolution for 16 inherited types.
- Supported backends: `wasm`, `wasm-gc`, `js`, `native`. No network, JS
  runtime, script execution, real OAuth flow, or upstream npm package is
  required at runtime. Vendored licenses and notices are in THIRD_PARTY.md and
  `src/internal_encoding` / `src/property/LICENSE-faker`.
- Reproduce from a clean snapshot of `public`:
  - `moon fmt --check`
  - `moon check --target all --deny-warn`
  - per target: `moon build --target <t> --deny-warn`, `moon check --target <t> --deny-warn`, `moon test --target <t> --deny-warn`, `moon run examples/collection --target <t>`
  - independent consumer: T2 boundary and T3 package-pointed consumer in the
    run directory; `moon tree` must resolve the local snapshot module.
- Known language/contract boundaries are listed in compliance and T1/T2/T3
  receipts; they are not silently converted into passing compatibility
  claims. T4 independent sign-off has not been performed.

The following historical stage sections are retained for traceability.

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

## Stage 1 — property infrastructure

Scope: `PropertyBase`, `Property`, `PropertyList`, `MutationTracker` and the
variable substitution engine they depend on. Later object-model types are not
part of this stage.

Procedure identical to stage 0: `_build/` removed first, commands run in the
listed order, 17 steps, every step exit 0.

| # | Command | Exit code | Observed output |
| --- | --- | --- | --- |
| 1 | `moon version --all` | 0 | `moon`, `moonc`, `moonrun` versions above |
| 2 | `moonc -v` | 0 | `v1.0.0-rc1+3c0520448 (2026-11-26)` |
| 3 | `moon update` | 0 | `Registry index updated successfully` / `Symbols updated successfully` |
| 4 | `moon fmt --check` | 0 | no formatting differences |
| 5 | `moon check --target all --deny-warn` | 0 | `Finished. moon: ran 18 tasks, now up to date` |
| 6 | `moon build --target wasm --deny-warn` | 0 | `Finished. moon: ran 2 tasks, now up to date` |
| 7 | `moon check --target wasm --deny-warn` | 0 | `Finished. moon: no work to do` |
| 8 | `moon test --target wasm --deny-warn` | 0 | `Total tests: 149, passed: 149, failed: 0.` |
| 9 | `moon build --target wasm-gc --deny-warn` | 0 | `Finished. moon: ran 2 tasks, now up to date` |
| 10 | `moon check --target wasm-gc --deny-warn` | 0 | `Finished. moon: no work to do` |
| 11 | `moon test --target wasm-gc --deny-warn` | 0 | `Total tests: 149, passed: 149, failed: 0.` |
| 12 | `moon build --target js --deny-warn` | 0 | `Finished. moon: ran 2 tasks, now up to date` |
| 13 | `moon check --target js --deny-warn` | 0 | `Finished. moon: no work to do` |
| 14 | `moon test --target js --deny-warn` | 0 | `Total tests: 149, passed: 149, failed: 0.` |
| 15 | `moon build --target native --deny-warn` | 0 | `Finished. moon: ran 2 tasks, now up to date` |
| 16 | `moon check --target native --deny-warn` | 0 | `Finished. moon: no work to do` |
| 17 | `moon test --target native --deny-warn` | 0 | `Total tests: 149, passed: 149, failed: 0.` |

Steps 7, 10, 13 and 16 report `no work to do` because step 5 already checked all
four backends on the same inputs; these are cache hits, not skipped checks.

`PropertyList::remove_item` and the `assimilate` failure path for members that
cannot update now have dedicated assertions (`property_list_test.mbt:577` and
`:604`); the earlier gap is closed.

## Stage 2 — variables and layered scopes

Scope: `Variable`, `VariableList`, `VariableScope`, their typed conversions,
layered lookup, mutation replay and JSON representation. Faker generation is
outside the package; unresolved dynamic tokens remain unchanged.

Procedure identical to stage 1: `_build/` removed first, then version, update,
format, all-target check and per-target build/check/test. All 17 steps exited 0.
Each of wasm, wasm-gc, js and native reported:

```
Total tests: 187, passed: 187, failed: 0.
```

The 149 stage 0 and stage 1 tests remain passing. Stage 2 adds 38 test blocks
covering typed conversion, duplicate/disabled variables, prefix handling,
layer precedence, object synchronisation, mutation replay and serialisation.
The separate upstream migration ledger records 166 declarations, including one
upstream-skipped case and the typed-model differences; it is not equated with
this runtime test count.

## Stage 3 — request primitives and URL

Scope: `Header`, `HeaderList`, `QueryParam`, `FormParam`, `RequestBody` and
`Url`, including parsing, serialisation, query editing and path variables.
This is a typed model: JavaScript prototype checks and runtime mutation of a
field into an unrelated type are recorded as differences, not passed tests.

`moon fmt --check`, `moon check --target all --deny-warn`, and build, check and
test for wasm, wasm-gc, js and native all exited 0. Every target reported:

```
Total tests: 236, passed: 236, failed: 0.
```

The private ledger at `work/phase3/ledger.md` accounts for all 274 upstream
declarations: 244 MIGRATED, 29 DIFFERENT and 1 UPSTREAM_SKIPPED. Seven ReDoS
cases are differences because the tests use reduced-size linear inputs rather
than the upstream sizes or timing contract. No faker, JavaScript execution,
network transport or real OAuth flow is included.

## Stage 4 — authentication, scripts and events

Scope: `RequestAuth` with standard v2.1 type identifiers and custom type
preservation, plus `Script`, `Event` and `EventList` as data models. Authentication flows,
JavaScript execution and network transport are not performed.

`moon fmt --check`, `moon check --target all --deny-warn`, and build, check and
test for wasm, wasm-gc, js and native all exited 0. Every target reported:

```
Total tests: 255, passed: 255, failed: 0.
```

The private ledgers at `work/phase4/ledger.md` and
`work/phase4/event-list-ledger.md` account for all 71 upstream declarations:
62 MIGRATED and 9 DIFFERENT. Differences are limited to dynamic
JavaScript calling conventions, prototype checks, a deprecated API and typed
parent values; each has a concrete reason rather than a pass claim.

## Stage 5 — content types, matching and responses

Scope: `Description`, `Version`, `Cookie`/`CookieList`, `Certificate`/`CertificateList`,
`ProxyConfig`/`ProxyConfigList`, `UrlMatchPattern`/`UrlMatchPatternList` and
`Response`, including content metadata, byte streams, size and timing helpers.
At this stage `Response.originalRequest` remained raw JSON; stage 6 replaces it
with the formal Request model.

`moon fmt --check`, `moon check --target all --deny-warn`, and build, check and
test for wasm, wasm-gc, js and native all exited 0. Every target reported:

```
Total tests: 282, passed: 282, failed: 0.
```

The private ledger at `work/phase5/ledger.md` accounts for all 341 upstream
declarations: 266 MIGRATED, 66 DIFFERENT and 9 OUT_OF_SCOPE. Differences cover
JavaScript dynamic/prototype behavior, native Date/Buffer forms, raw regular
expression security cases and then-deferred Request conversion. Network transport,
Node request/file-system integration and native multi-byte iconv behavior are
not performed by this package.

## Stage 6 — requests, items, groups and collections

Scope: `Request`, `Item`, `ItemGroup` and `Collection`, including nested mixed
entries, parent links, auth and event inheritance, protocol profile behavior,
collection variables and v2.1 info serialization. `Response.originalRequest` is
now a formal `Request` with its own parent link and JSON representation.

`moon fmt --check`, `moon check --target all --deny-warn`, and build, check and
test for wasm, wasm-gc, js and native all exited 0 after the final changes.
Every target reported:

```
Total tests: 293, passed: 293, failed: 0.
```

The private ledger accounts for all 167 declarations from the four upstream
unit-test files: 142 MIGRATED and 25 DIFFERENT. Two mixed declarations are
counted as migrated because their JSON-expressible behaviors have direct
assertions; their JavaScript function/overload forms remain typed differences.
No JavaScript execution, network transport or real OAuth flow is included.

## Stage 7 — deterministic JSON and unknown-field retention

Scope: all 32 public export types have construction and JSON assertions, with
extension fields preserved according to this package's frozen specification.
`parse_json` exposes core parse errors, duplicate keys use last-value-wins,
and `collection_to_canonical_json` orders the v2.1 root fields before unknown
extensions. Nested extension objects retain null and Unicode data.

`moon fmt --check`, `moon check --target all --deny-warn`, and build, check and
test for wasm, wasm-gc, js and native all exited 0 after the final changes.
Every target reported:

```
Total tests: 298, passed: 298, failed: 0.
```

The private differential fixture was executed against the pinned upstream
source. All 32 upstream cases dropped the test extension fields; this package
intentionally preserves them under its stated contract and records that
behavioral difference rather than deleting the fields to match upstream.

## Stage 8 — upstream declaration accounting and encoding coverage

Scope: the 1,219 static test declarations across 37 pinned upstream unit-test
files now have one of four explicit outcomes. Query parameter unparse excludes
only a literal `true` disabled value, so a numeric value of `1` remains in the
query string. All six upstream disabled-state fixtures have direct assertions,
as do the expressible base64, byte-string, percent-codec and unresolved dynamic
token behaviors.

`moon fmt --check`, `moon check --target all --deny-warn`, and build, check and
test for wasm, wasm-gc, js and native all exited 0. Every target reported:

```
Total tests: 301, passed: 301, failed: 0.
```

The private accounting records 992 MIGRATED, 200 DIFFERENT, 25 OUT_OF_SCOPE and
2 UPSTREAM_SKIPPED declarations. Of the 1,217 declarations not skipped
upstream, 81.51% have direct MoonBit behavior evidence. This is a static
declaration accounting, not a count of upstream runtime tests or a claim that
all JavaScript behaviors are identical. Differences include dynamic JavaScript
calling conventions, prototypes, native Buffer/Date forms, typed APIs and the
original ReDoS input/timing contracts. Faker generation, JavaScript execution,
network transport and real OAuth remain outside the package.

## Stage 9 — documentation, metadata and release candidate

Scope: the README and runnable collection example, the 37-file compliance
matrix, complete third-party notices, qualified `CGYH/moonpostman` metadata and
the four-target GitHub Actions matrix. The source example exercises nested
collection construction, lookup, query parsing and deterministic JSON round
trips without network access.

A real example run exposed a Collection identity serialization defect: the
`info._postman_id` alias was also emitted as generic underscore metadata on a
second serialization. Collection now adopts that identity into its v2.1 info
field and excludes the duplicate projection. New assertions cover both the
metadata-only identity form and complete canonical-text round trips. All 301
existing test blocks still pass; no test was deleted or had its expected value
weakened.

`moon fmt --check`, `moon check --target all --deny-warn`, and build, check and
test for wasm, wasm-gc, js and native all exited 0 after the final source
changes. Every target reported `301/301` tests passing and the same example
output:

```
requests=1
query=locale=en&draft=1
collection=Greeting API
```

The real `moon package` command produced a 70-file local archive. The archive
contains `LICENSE`, `README.md`, `THIRD_PARTY.md`, two documentation files, the
two example files, `moon.mod` and the 62 source/package files. It contains no
upstream JavaScript, schema document, internal report, build output, local
credentials or CI-only files. The compliance matrix was independently compared
row by row with the full 1,219-declaration ledger, and the third-party license
body matches the pinned upstream license text.

The CI workflow has a separate native, js, wasm and wasm-gc job. Each job runs
the toolchain-floor assertion, registry update, format check, build, check,
tests and the example. The installation script was run locally with
`bash -n` and then executed successfully against the recorded toolchain.

## Test inventory

| File | Tests | Contract covered |
| --- | --- | --- |
| `src/metadata_test.mbt` | 2 | schema URL and format version stay consistent |
| `src/text_test.mbt` | 5 | Unicode code point counting, ASCII detection |
| `src/json_canonical_test.mbt` | 11 | key ordering, nesting, scalars, escaping, repeatability, explicit parse errors |
| `src/property/property_base_test.mbt` | 26 | meta extraction, parent chain and list-skip, plural serialisation, field omission |
| `src/property/property_test.mbt` | 41 | id priority, description reuse, variable resolution, 19-pass substitution, array variable definitions, field retention |
| `src/property/property_list_test.mbt` | 43 | index consistency, removal and unlinking, multi-value aggregation, assimilate, toString fallbacks |
| `src/property/mutation_tracker_test.mbt` | 22 | compaction, application order, rejection of malformed mutations |
| `src/variable/variable_test.mbt` | 18 | scalar and container conversions, metadata, type recasting, JSON round trip |
| `src/variable/variable_list_test.mbt` | 20 | list synchronisation, layered precedence, prefix, disabled values, mutation replay |
| `src/request/header_test.mbt` | 9 | header parsing, folding, list construction, unparse and UTF-16 size |
| `src/request/query_test.mbt` | 20 | query integrity, reserved characters, strict disabled states, form metadata and all body modes |
| `src/request/encoding_test.mbt` | 2 | base64, byte-string conversion, percent codecs and dynamic token preservation |
| `src/request/url_test.mbt` | 21 | URL decomposition, variables, query editing, serialisation and linear long inputs |
| `src/request/auth_script_test.mbt` | 16 | auth selection and updates, script source/id/src, event replacement and JSON |
| `src/request/event_list_test.mbt` | 3 | listener filtering, disabled events, inheritance order and JSON editing |
| `src/request/content_test.mbt` | 16 | matching, cookie/version, certificate/proxy and encoding behavior |
| `src/request/response_test.mbt` | 11 | response streams, sizes, timing, MIME and content disposition |
| `src/request/request_test.mbt` | 6 | request construction/update, headers/query/auth, size and formal originalRequest |
| `src/request/item_group_collection_test.mbt` | 5 | mixed nesting, traversal, parent/auth/event inheritance, variables and collection JSON |
| `src/json_roundtrip_test.mbt` | 4 | all 32 exports, unknown fields, null/Unicode, duplicate keys and ordered Collection encoding |
| `src/document_integrity_test.mbt` | 10 | auth removal, variable identity, raw/body/path preservation, strict imports, metadata, indexes, MIME and JSON numeric limits |
| **Total** | **311** | |

## Determinism

`canonical_json` emits object members in ascending code-unit order, so the same
value always encodes to the same bytes regardless of insertion order.
`src/json_canonical_test.mbt` encodes one document 50 times and asserts the
text is unchanged, and re-encodes a parsed document to the same text.

## Release verification — 0.1.0

The publication candidate was exported from commit
`e040fbe1c862a2973b80741fff958ac21475db4a`, then built and tested in that
clean export. All four targets again passed 301/301 tests and the example.
`moon publish` ran once from that export and returned `Server status: 200 OK`;
its pre-upload extracted-package check passed. This did not create a second
registry version.

GitHub Actions run `50717384655`, for the same commit, completed successfully
with all four jobs: native, js, wasm and wasm-gc. The installer reported that
CI used the newer Moon release `0.1.20261207` while `.moonbit-version` records
the locally verified `0.1.20261126`; this is an informational warning, not a
failed compiler-floor assertion.

The mooncakes manifest at `https://mooncakes.io/api/v0/manifest/CGYH/moonpostman`
was read after publication and reports:

- `latest_version: 0.1.0`;
- `build_status: success`;
- `yanked: false`;
- checksum `c71bf65ef7fadd326c3730fda7c0ba3d6cab4a54e6239592277778e8b7d1c9a6`,
  matching the clean-export archive.

A newly created consumer outside the repository ran
`moon add CGYH/moonpostman@0.1.0`. `moon tree` resolved that exact registry
version. All 70 downloaded files are byte-for-byte identical to the candidate
archive, including the README, license and third-party notices. The README's
code block passed `moon check --target all --deny-warn` in this consumer and
`moon run . --target native` printed `say-hello`.

The 0.1.0 code, its publication-candidate commit, that registry release and
its independently downloaded package therefore referred to the same reviewed
content. The later acceptance-record addition required the separate 0.1.1
release documented below; the immutable 0.1.0 archive was not replaced.

## Final release verification — 0.1.1

The 0.1.1 candidate was exported from commit
`9aed6250237595aabfcc95bb7219a71ec62c4da6`. In that clean export, all four
targets passed 301/301 tests and the example. The 70-file archive has checksum
`6e08e881987d628f0dcd8173113747507c164db28e8fbfff6837519d94789344` and contains
no internal work material or build output.

`moon publish` returned `Server status: 200 OK` after its extracted-package
check. The registry manifest subsequently reported `latest_version: 0.1.1`,
`build_status: success` and `yanked: false`, with the same checksum.

GitHub Actions run `50719620016` for the candidate commit completed with
successful native, js, wasm and wasm-gc jobs. A new independent consumer ran
`moon add CGYH/moonpostman@0.1.1`; its dependency tree selected that version.
All 70 downloaded files match the candidate archive byte-for-byte. The README
code passed all-target checking and native execution printed `say-hello`.

The code, GitHub candidate commit, mooncakes latest release and independent
registry download are consistent for 0.1.1. Version 0.1.0 remains available as
an earlier, immutable release and is not misrepresented as latest.

## Remediation — document integrity and migration evidence

Independent regression cases exposed data loss not detected by checking only
stable re-serialization. The library now clears inactive authentication fields
from the model-backed export rather than reviving them from the original
Property object. Variable identity, required empty collection names, raw-only
URLs, object path segments and raw bodies without `mode` are retained.
Explicit nulls and description/metadata extensions have document-preserving
exports. List lookup follows the member's current index key.

`Collection::from_document_json` rejects invalid root/info/item/request shapes
and non-string methods with field paths. Its document-preserving export and
the related Request/Response functions retain explicit nulls; the SDK-style
normalized Request view remains separately available. The strict importer's
five invalid-input cases have direct rejection assertions.

The MIME implementation now covers the two incorrectly inferred upstream
cases, and the missing environment-conditional MP3 declaration is included in
the accounting. The 37 files have 1,220 static call sites: 993 MIGRATED, 200
DIFFERENT, 25 OUT_OF_SCOPE and 2 UPSTREAM_SKIPPED. The two MIME declarations
have direct current evidence rather than a generic reference to a broad test.

All four targets pass 311/311 test blocks. The adapted 17 independent
document-integrity cases pass on every target, with null-preservation cases
calling the explicit document-preserving API as allowed by the independent
review. All 34 independent collection fixtures have the expected Draft 4
outcome: valid documents serialize without schema errors, all five invalid
structures are rejected, and re-export is stable. The 32 MIME inputs and 127
string URL cases match the pinned upstream assertions on all four targets.

The CI toolchain check now compares semantic version components and retains
compiler build metadata. A final compiler release is accepted after its rc1
floor; no commit-hash ordering is used.

## Not covered by this record

- identical runtime behavior for declarations recorded as DIFFERENT or OUT_OF_SCOPE.

The compatibility matrix remains the authoritative statement of those
boundaries; successful publication does not change them.
