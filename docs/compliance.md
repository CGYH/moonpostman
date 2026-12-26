# Collection SDK compliance matrix

Compatibility is measured against the fixed upstream commit
`42072b6c56ea9dc1c13406e974673151e8daa0b5` of
`postmanlabs/postman-collection` 5.3.1. This document describes the offline
object-model scope, not an execution or transport engine.

## Status meanings

| Status | Meaning |
| --- | --- |
| MIGRATED | A direct MoonBit assertion or typed behavior supplies evidence for the declaration. |
| DIFFERENT | The JavaScript call shape, prototype behavior, native runtime representation, original security input/timing contract, or another specified behavior is not reproduced. Related pure-data coverage does not make the original declaration equivalent. |
| OUT_OF_SCOPE | The declaration depends on network/Node transport or another explicitly excluded capability. Data models associated with those capabilities remain implemented where applicable. |
| UPSTREAM_SKIPPED | The pinned upstream test is explicitly skipped; it is not counted as a passing declaration. |

The table accounts for **static call sites**, including one environment-conditional `it`/`it.skip` site, not runtime test invocations.
A declaration inside a JavaScript loop may generate several upstream runtime
cases. One conditional call site may execute or be skipped by the environment. The MoonBit
suite currently contains 431 test blocks, a different unit
of measurement.

## Summary

| Status | Declarations |
| --- | ---: |
| MIGRATED | 1,006 |
| DIFFERENT | 203 |
| OUT_OF_SCOPE | 11 |
| UPSTREAM_SKIPPED | 2 |
| **Total** | **1,222** classified / **1,222** static |

Of the 1,220 declarations not explicitly skipped upstream, 82.46% are recorded
as MIGRATED in the updated aggregate ledger. This does **not** mean 82.46%
runtime equivalence. The independent T1 scan confirmed all 1,222 static sites
and all 37 per-file counts. The two previously unclassified Node-only utility
sites now have exact typed witnesses, and all 14 former out-of-scope dynamic
declarations are reclassified (11 MIGRATED, 3 DIFFERENT). The prior private
declaration-level classification ledger is not available on this checkout;
unchanged per-file classifications below are inherited, not independently
reverified. See [T1 evidence](t4-t1-declarations.md) for the reproducible
source inventory, explicit evidence overlay, and separate API signature audit.

## Per-file accounting

| Upstream test file | Total | Migrated | Different | Out of scope | Upstream skipped |
| --- | ---: | ---: | ---: | ---: | ---: |
| certificate-list.test.js | 5 | 3 | 2 | 0 | 0 |
| certificate.test.js | 14 | 12 | 2 | 0 | 0 |
| collection.test.js | 15 | 13 | 2 | 0 | 0 |
| content-info.test.js | 48 | 23 | 25 | 0 | 0 |
| cookie-list.test.js | 1 | 0 | 1 | 0 | 0 |
| cookie.test.js | 42 | 34 | 8 | 0 | 0 |
| description.test.js | 10 | 7 | 3 | 0 | 0 |
| dynamic-variables.test.js | 14 | 11 | 3 | 0 | 0 |
| event-list.test.js | 13 | 11 | 2 | 0 | 0 |
| event.test.js | 19 | 16 | 3 | 0 | 0 |
| form-param.test.js | 9 | 8 | 1 | 0 | 0 |
| header-list.test.js | 7 | 6 | 1 | 0 | 0 |
| header.test.js | 28 | 22 | 5 | 0 | 1 |
| item-group.test.js | 51 | 37 | 14 | 0 | 0 |
| item.test.js | 47 | 41 | 6 | 0 | 0 |
| mutation-tracker.test.js | 29 | 21 | 8 | 0 | 0 |
| property-base.test.js | 27 | 17 | 10 | 0 | 0 |
| property-list.test.js | 76 | 63 | 13 | 0 | 0 |
| property.test.js | 30 | 26 | 4 | 0 | 0 |
| proxy-config-list.test.js | 36 | 33 | 3 | 0 | 0 |
| proxy-config.test.js | 38 | 34 | 4 | 0 | 0 |
| query-param.test.js | 22 | 17 | 5 | 0 | 0 |
| request-auth.test.js | 16 | 13 | 3 | 0 | 0 |
| request-body.test.js | 45 | 42 | 3 | 0 | 0 |
| request.test.js | 54 | 51 | 3 | 0 | 0 |
| response-mime.test.js | 8 | 8 | 0 | 0 | 0 |
| response.test.js | 65 | 48 | 8 | 9 | 0 |
| script.test.js | 23 | 22 | 1 | 0 | 0 |
| superstring.test.js | 3 | 1 | 1 | 1 | 0 |
| url-match-pattern-list.test.js | 4 | 4 | 0 | 0 | 0 |
| url-match-pattern.test.js | 59 | 51 | 8 | 0 | 0 |
| url.test.js | 164 | 150 | 14 | 0 | 0 |
| util.test.js | 22 | 14 | 8 | 0 | 0 |
| variable-list.test.js | 18 | 14 | 3 | 1 | 0 |
| variable-scope.test.js | 98 | 87 | 10 | 0 | 1 |
| variable.test.js | 50 | 36 | 14 | 0 | 0 |
| version.test.js | 12 | 10 | 2 | 0 | 0 |
| **Total** | **1,222** | **1,006** | **203** | **11** | **2** |

## Deliberate scope boundaries

| Capability | Treatment |
| --- | --- |
| Script execution | `Script` and `Event` are modeled and serialized; `exec` is not run. |
| Network requests and Node transport | Request/response data is modeled; no request is sent and no fixture is fetched at runtime. |
| Faker dynamic variables | All 118 audited keys resolve: four V1 host/time keys plus 114 Faker 5.5.3 English keys. The full alphanumeric, directory, English name/country/job and internet-domain tables, alongside phone, IPv4/IPv6, MAC, color, coordinate, city, street-name, username, email, domain, URL and full-name/job-title generation, replace former samples for 31 keys. An additional 36 keys now use complete English commerce, company, hacker, database, month/weekday, currency, transaction and lorem word tables or actual company/product/finance composition and numeric ranges. Another 21 keys now use the pinned lorem and random-word composition, MIME/file-type/extension domains, filenames, street-address and hacker-phrase formats, and password character domain. The final four former fixed-sample keys (BIC, IBAN, Bitcoin, UserAgent) now use the pinned finance and UA format algorithms. No fixed sample pools remain. Date ranges and the no-argument SVG data URI now match pinned upstream output in UTC, preserving existing injected-source counts. The independent 118-key, 7,552-case differential matches all sampled values and draws in SDK mode (7,488 exact strings and 64 valid independently generated GUIDs). Host defaults to SDK draw order; injected sources retain legacy draw behavior unless opted in with `sdk_draws=true`. See [V2 differential audit](t4-v2-generators.md). Degenerate rejection sources terminate via bounded fallbacks; this is intentional divergence from unbounded upstream rejection. Host random units use entropy where supplied; wasm-gc without entropy uses a per-instance advancing non-cryptographic SplitMix64 stream, not a single clock value. Unknown keys stay unresolved; overrides/disabled/repeated/document preservation tested. |
| Substitution engine | Plain snapshot vs VariableList null/array/object rendering, root string/array rules for `replace_substitutions_in`, VariableScope string/array wrapping, 19-pass limit, token edge cases, closure/override/disabled/repeated evaluation, and all 118 dynamic keys through public replace paths are covered. Moon `replace_substitutions_in` root arrays become numeric-key objects, matching the reference static helper; VariableScope preserves wrapped arrays. |
| Current-object resolution | 16 inherited composite types expose `to_object_resolved` and `find_substitutions` over their full current `to_json`, not only the base property projection. Request header/URL edits re-resolve and removals disappear; parent-chain root variables, explicit scope, overrides, ignore-own behavior and no-source errors are tested. Folder/Item/Request/Response incidental `variable` arrays stay document/model-accessible but are not SDK resolution sources. The additive `to_sdk_object_resolved` views cover Collection, ItemGroup, Item, Request and Response with upstream SDK serialization and Request ownership semantics. |
| Response charset decoding | Stream Buffer decoding uses the vendored WHATWG encoding core, generated iconv-lite SBCS tables and an alias/special-label layer. The R2 repair corrects UTF-16/32, CESU-8, binary and multibyte encodings; an independent corpus of 6,592 cases plus 2,177,424 DBCS cases per target has zero differences across all four targets. See [R2 differential evidence](t4-r2-differential.md). R3 real-header rerun is covered by the R3 consumer. |
| Content info and signatures | MIME 3.0.0/mime-format 2.0.2 forward tables and 58 file-type 3.9.0 signature rules are generated; the reverse extension table has no SDK entry and is not used. |
| JSON/JSONP parsing | BOM handling matches liquid-json 0.3.1 (including U+FEFF/U+BBBF and UTF-16/UTF-8 byte markers), comments/trailing commas are rejected, errors carry line/column/context, and optional reviver paths cover objects, arrays, root deletion and JSONP. |
| Status, size and timing | The 69 http-reasons 0.1.0 names/details match the pinned database; 100–599 details fall back to code-only for unknown codes. Size follows JS numeric coercion; `size_json()` preserves string downloadedBytes/concatenated total, while typed `size()` is a numeric projection. timingPhases follows JS falsy secureConnect and NaN-to-null missing-field behavior. |
| Response composition | R1 NodeResponse offline records cover the seven response scenarios (GET, form bytes, file data URI, duplicate headers, gzip, deflate, UTF-8). dataURI uses raw bytes, encoding honors non-empty Content-Encoding and body gzip detection, and Item/Collection SDK/document export round-trips responses, cookies, headers, timing, binary stream and original request. |
| Collection tree and traversal | ItemGroup/Collection add `for_each_item_with_parent` and `for_each_item_group_with_parent`; leaf false stops only the current group loop, nested false does not stop outer layers, and group callbacks receive the immediate parent. Script exec is retained when src is added and blocked from later exec updates while src exists, matching the reference. |
| Version and dual views | Version follows semver 7.7.1 for leading `v`, numeric components, prerelease/build identifiers and invalid resets; prerelease/build serialize as comma-joined strings (empty arrays stay arrays). The separate `to_sdk_json` projections use upstream root metadata and typed Version object fields; the legacy `to_json` remains extension-retaining, while `to_document_json` preserves root metadata, explicit auth/info nulls and document-only fields; both read-modify-write paths are exercised by the package-external consumer. |
| OAuth flows | OAuth 1/2 and other auth fields are modeled; authorization, callbacks, refresh and remote token exchange are not performed. |
| postman-runtime | Not part of this package. |

## Types of remaining differences

- JavaScript prototypes, `instanceof`-style brand tests and dynamic argument
  overloads do not translate literally into statically typed MoonBit values.
- Native `Buffer`, `Date`, regular-expression and function values are not
  claimed to be equivalent to byte arrays, JSON values or typed callbacks.
- The existing full-glob API intentionally differs from the pinned SDK’s
  first-star regex semantics. The additive strict SDK URL pattern view
  has zero differences in 180,938 independently generated path/URL cases
  per target, including syntax-error witnesses. The strict matcher uses a
  non-backtracking automaton; see [SDK pattern audit](t4-sdk-url-pattern.md).
- Original ReDoS cases that prescribe very large inputs or timing behavior are
  DIFFERENT when only a reduced-size linear-input test exists.
- Unknown-field retention follows this package's explicit extension contract.
  The pinned JavaScript implementation may discard such fields; this is a
  recorded behavioral difference, not silent loss.

The implementation evidence for each declaration is maintained in the private
migration ledger. This public matrix provides the reproducible per-file totals
without redistributing upstream tests or source files.
