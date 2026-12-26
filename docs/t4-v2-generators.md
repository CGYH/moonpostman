# V2 independent full dynamic-generator differential

Pinned: Postman Collection 5.3.1 commit
42072b6c56ea9dc1c13406e974673151e8daa0b5 and @faker-js/faker 5.5.3
English locale. This is an independent corpus, not the unavailable original
T4 report or a proof of all possible random input sequences.

## Method and baseline

`.github/scripts/compare-v2-generators.cjs` enumerates the actual SDK dynamic
dictionary, freezes the clock at 2025-01-01T00:00:01.499Z in UTC, and uses
the same seeded 32-bit LCG stream for each key and each of 64 samples on
both implementations. It overrides the actual Faker Mersenne `rand(max,min)`
call at the uniform-unit draw boundary (same flooring and range), and
`Math.random` for the SDK randomInt. The upstream generator implementations
and definitions are otherwise unchanged. The MoonBit executable calls the
actual DynamicVariables.lookup. The harness compares string values and random
draw counts. SDK raw numbers, booleans and Dates are stringified to differ
only where the substitution-facing typed contract differs. GUIDs use an
independent UUID source, so compare UUIDv4 format rather than literal bytes.
No network calls or actual accounts/passwords are involved.

**Baseline legacy (JS)**: 118 × 64 = 7,552 samples. 6,868 literal matches,
128 UUID/GUID format-only matches, 556 literal mismatches on 9 keys, and
1,494 draw-count differences. The actual generator differences were
avatar, bank account, city, card mask, currency symbol, password, phone,
phone with extension, and street address. Former implementations covered
their value domains but collapsed or reordered random draws. The constant
image generators and randomUUID also used different draw contracts.

## Repair and intentional compatibility

- The new SDK draw mode reproduces per-digit phone, account, mask and
  street-address generation; city templates consume draws in the same
  order as Faker; avatar generates both candidates before selecting one.
- Currency symbols sample the original full ordered currency table with
  rejection of empty symbols. Passwords sample the original ASCII range
  and reject characters outside JS `\w`. For degenerate injected sources,
  256 empty-symbol draws or 1,024 password draws trigger a fallback from
  the same conditional domain instead of the upstream's unbounded loop or
  recursion. This safety exception is deliberate.
- SDK randomUUID consumes Faker-style random nibble draws with correct
  version/variant; guid still uses the injected UUID source. The
  no-argument constant image generators consume no random draws in SDK mode.
- `DynamicVariables::host()` defaults to SDK draw order (opt out using
  `host(sdk_draws=false)`). Explicit `with_generators(clock, random, uuid)`
  preserves the established injected-source contract by default:
  opt in with `sdk_draws=true` to reproduce pinned draw order. Existing
  legacy assertions remain unchanged; the legacy differential above still
  produces the same counts after the repair.
- These are synthetic data generators, not a cryptographic security
  boundary. Host fallback entropy limitations on wasm-gc remain documented.

## Result

Per target, SDK mode: 7,552 samples, 7,488 exact values, 64 valid GUIDv4
format comparisons, **0 value mismatches and 0 draw-count mismatches**.
All 118 keys are represented. This is much stronger than validating only
nonempty output; it is still a finite sample, and not a proof that all
possible data distributions or pathological sources are identical.

Reproduce (after putting the fixed MoonBit toolchain on PATH):

    TZ=UTC node .github/scripts/compare-v2-generators.cjs /path/to/postman-collection js /tmp/v2-sdk.json sdk
    TZ=UTC node .github/scripts/compare-v2-generators.cjs /path/to/postman-collection js /tmp/v2-legacy.json legacy

Repeat with native, wasm, wasm-gc. The SDK run fails if its sampled value
or draw count comparisons diverge. Each report includes per-key counts
and mismatches. The legacy run intentionally records differences instead
of failing. The original generated table script now also includes the
unfiltered currency-symbol order.

Recorded per-key and per-target totals: [V2 evidence CSV](audit/v2-generator-differential.csv).
Validation on MoonBit 0.1.20261218 / moonc 1.0.0-rc3+59b6157b9:
425/425 strict tests, builds and collection examples on all four targets;
all-target info/check, format and diff checks passed.
