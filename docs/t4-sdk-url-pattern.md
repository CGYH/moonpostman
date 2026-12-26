# T4 strict SDK URL match pattern boundary audit

Fixed reference: postman-collection 5.3.1 commit
42072b6c56ea9dc1c13406e974673151e8daa0b5.

The fixed JavaScript implementation converts every `?` to regex dot,
but only its **first** `*` to dot-star. Later stars quantify the previous
atom. Thus `/*a*b` matches `/xyzb` (the repeated a can occur zero times),
and `/a**b` constructs an invalid regular expression. Existing MoonPostman
full-glob matching intentionally differs and has a substantial compatibility
surface; the previous performance repair does not change that behavior.

The additive strict view is `UrlMatchPattern::test_sdk_path`,
`matches_sdk_url`, `get_sdk_protocols`, `test_sdk_protocol`,
`test_sdk_host`, `test_sdk_port`, and the analogous list matcher. The additive certificate/proxy consumer
views `Certificate::can_apply_to_sdk`, `CertificateList::resolve_one_sdk`,
`ProxyConfig::matches_sdk_url`, and `ProxyConfigList::resolve_sdk` propagate
this interpretation through match and bypass lists rather than changing
legacy selection behavior.
Strict parsing also mirrors duplicate protocol deduplication, permits
wildcard protocol only first, rejects a colon in the host, rejects path
line terminators, treats the empty explicit port as falsy for default
port resolution, and uses UTF-16 code-unit matching. Where the JS constructor
would throw for an invalid regexp, the strict methods raise
`SdkUrlPatternError::InvalidRegexp` at evaluation time. Invalid pattern
grammar returns false from full URL matching and raises `InvalidPattern`
from direct path/host/port queries, as applicable. The existing model
constructor and ordinary methods remain nonthrowing; this is a typed
error/lifecycle adaptation, not literal JS constructor behavior.

The strict matcher never executes a generated backtracking regex.
No/one-star paths use the existing fast full-glob engine, with JavaScript
dot's four line terminators excluded. Multi-star paths compile into
literal/any atoms with optional repetition. It strips anchored fixed
prefix/suffix, compacts adjacent equivalent star atoms, then matches via a
64-bit position automaton with broadword epsilon closure. Complexity
is O(pattern + text × ceil(atoms/64)) per match (constant six closure
steps per word), O(pattern) memory. This is not a claim of universal
linear-time matching for arbitrarily large patterns and texts; it avoids
exponential regex backtracking. Long adversarial repetitions and word
boundaries are covered separately by MoonBit regressions, not run through
the vulnerable JS regexp.

## Independent differential

`.github/scripts/compare-sdk-url-pattern.cjs`: 1,378 patterns (short exhaustive
plus escaped characters, invalid syntax, dot line terminators and Unicode)
× 131 paths, plus 21 complete URL patterns × 20 URLs. Total **180,938**
comparisons per backend, including 33,163 repeated syntax-error witnesses.
Legacy full-glob API has 38,190 different results in that corpus; new strict
API has zero differences. The script compares actual pinned JS
`UrlMatchPattern.testPath/test` with strict typed values/errors; syntax
exceptions are distinct from invalid-pattern errors. Twelve additional upstream consumer reference outcomes verify
certificate selection and proxy bypass behavior. The complete URL
cases also exercise duplicate/invalid protocols, default/empty ports,
wildcard hosts and malformed pattern grammar. The short corpus is separate
from the original T4 report and the prior full-glob 165,165-case recurrence.

    node .github/scripts/compare-sdk-url-pattern.cjs /path/to/postman-collection js /tmp/sdk-pattern.json

Repeat for native, wasm, wasm-gc. A nonzero strict mismatch count exits
with failure. Existing full-glob behavior and tests are retained.

Validation on MoonBit 0.1.20261218 / moonc 1.0.0-rc3+59b6157b9:
431/431 strict tests on js, native, wasm and wasm-gc, each with 180,938
zero-difference strict comparisons. Builds and collection examples passed
on all four; all-target info, check, formatting and diff checks passed.
