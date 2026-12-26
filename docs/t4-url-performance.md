# T4 URL and glob performance follow-up

This is an independent stress corpus, not a replay of the unavailable
original T4 timing files. Baseline: cumulative 9a31b51; fixed JS reference:
postman-collection 5.3.1, commit 42072b6c56ea9dc1c13406e974673151e8daa0b5.

- The old glob DP allocated and copied a text-length boolean row for every
  pattern unit. The JS long-glob regression (30,000-character literal,
  repeated stars and a repeated-prefix interior segment) exceeded a 12s
  shell timeout. After repair it passed in 2.13s including incremental
  compilation. Literal and star-separated patterns now have linear
  O(pattern length + text length) matching time: anchor the prefix/suffix,
  collapse runs of stars implicitly, and search literal interiors using KMP.
  A segment containing '?' uses sparse per-word Shift-And masks, with
  O(segment length + scanned text length × ceil(segment length / 64))
  worst-case time and O(segment length) space, no regex backtracking.
  These are UTF-16 code-unit matches, as before.
- URL variable restoration previously scanned all earlier variables for
  each normalized field segment. Binary search the monotonic replacement
  offsets and scan only actual overlaps; path variable deduplication now
  uses a map while preserving first-occurrence output order. The JS
  20,000-path-variable / 1,000-query-variable test passed both before
  (1.23s) and after (0.47s), including runner overhead, so this is an
  observed improvement, not an alleged baseline timeout.
- Exhaustive independent short-glob recurrence: 1,365 patterns × 121
  texts = 165,165 comparisons per target. Cross-word '?' cases and
  restoration of every URL component are covered, along with long
  positive and negative cases.
- The SDK witness script validates 11 ordinary glob cases and one URL
  fixture against the exact pinned JS source. Existing MoonBit full
  glob semantics are intentionally preserved here: SDK 5.3.1 converts
  only the first '*' to '.*', so e.g. '/a**b' throws and '/*a*b'
  matches '/xyzb' in JS but not the MoonBit glob. This known prior
  divergence is not claimed repaired by the performance change; strict
  SDK pattern semantics are now available in the additive
  [strict SDK view](t4-sdk-url-pattern.md).

Validation: MoonBit 0.1.20261218 / moonc 1.0.0-rc3+59b6157b9:
420/420 strict tests, build and collection example on each of js, native,
wasm and wasm-gc; all-target strict check, format and diff check passed.
