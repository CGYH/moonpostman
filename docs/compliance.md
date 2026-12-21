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
| OUT_OF_SCOPE | The declaration depends on faker generation, network/Node transport, or another explicitly excluded capability. Data models associated with those capabilities remain implemented where applicable. |
| UPSTREAM_SKIPPED | The pinned upstream test is explicitly skipped; it is not counted as a passing declaration. |

The table accounts for **static call sites**, including one environment-conditional `it`/`it.skip` site, not runtime test invocations.
A declaration inside a JavaScript loop may generate several upstream runtime
cases. One conditional call site may execute or be skipped by the environment. The MoonBit suite currently contains 311 test blocks, a different unit
of measurement.

## Summary

| Status | Declarations |
| --- | ---: |
| MIGRATED | 993 |
| DIFFERENT | 200 |
| OUT_OF_SCOPE | 25 |
| UPSTREAM_SKIPPED | 2 |
| **Total** | **1,220** |

Of the 1,218 declarations not skipped upstream, 81.53% are MIGRATED. This is a
statement about declaration-level evidence, not 81.53% runtime equivalence.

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
| dynamic-variables.test.js | 14 | 0 | 0 | 14 | 0 |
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
| util.test.js | 20 | 12 | 8 | 0 | 0 |
| variable-list.test.js | 18 | 14 | 3 | 1 | 0 |
| variable-scope.test.js | 98 | 87 | 10 | 0 | 1 |
| variable.test.js | 50 | 36 | 14 | 0 | 0 |
| version.test.js | 12 | 10 | 2 | 0 | 0 |
| **Total** | **1,220** | **993** | **200** | **25** | **2** |

## Deliberate scope boundaries

| Capability | Treatment |
| --- | --- |
| Script execution | `Script` and `Event` are modeled and serialized; `exec` is not run. |
| Network requests and Node transport | Request/response data is modeled; no request is sent and no fixture is fetched at runtime. |
| Faker dynamic variables | Dynamic tokens remain unchanged unless an ordinary caller-provided variable resolves them; no generator is included. |
| OAuth flows | OAuth 1/2 and other auth fields are modeled; authorization, callbacks, refresh and remote token exchange are not performed. |
| postman-runtime | Not part of this package. |

## Types of remaining differences

- JavaScript prototypes, `instanceof`-style brand tests and dynamic argument
  overloads do not translate literally into statically typed MoonBit values.
- Native `Buffer`, `Date`, regular-expression and function values are not
  claimed to be equivalent to byte arrays, JSON values or typed callbacks.
- Original ReDoS cases that prescribe very large inputs or timing behavior are
  DIFFERENT when only a reduced-size linear-input test exists.
- Unknown-field retention follows this package's explicit extension contract.
  The pinned JavaScript implementation may discard such fields; this is a
  recorded behavioral difference, not silent loss.

The implementation evidence for each declaration is maintained in the private
migration ledger. This public matrix provides the reproducible per-file totals
without redistributing upstream tests or source files.
