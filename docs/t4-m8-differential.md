# T4 M8: Version safe integers and separate SDK/document projections

Reference: fixed Postman Collection 5.3.1 at
`42072b6c56ea9dc1c13406e974673151e8daa0b5` and semver 7.7.1.

The old Version parser multiplied Int32 values without range checks.
It wrapped otherwise-valid large versions and accepted invalid numbers
above JavaScript Number.MAX_SAFE_INTEGER. The repair checks each decimal
digit against 9,007,199,254,740,991, retains exact components, applies
the original-input 256 UTF-16-code-unit limit, and matches JavaScript
trim whitespace. The existing Int32 accessors remain source-compatible
and return None when a component is too large; the additive
`major_int64`, `minor_int64`, and `patch_int64` accessors expose the
complete safe-integer range. JSON serialization no longer wraps.

The pinned Version constructor accepts parsed version objects as-is.
`Version::to_sdk_json` follows that strict projection, keeping value
types and joining prerelease/build arrays like JavaScript; object
`version` populates the serialized `string`. The legacy model view
continues to retain extensions and support its established object
`string` alias. The strict Collection, ItemGroup and Item projection
methods use recognized SDK fields rather than the extension-retaining
legacy views, preserving normalized root underscore metadata from the
correct source, relocating id/name/description/version into info, and
using the existing strict Request/Response projections for children.
The literal document underscore map and unrelated root/info extensions
remain document data, not SDK fields. Explicit document info nulls
for version and description now survive document export when unedited.

## Differential evidence

`.github/scripts/compare-m8-sdk.cjs` compares against the actual
reference constructors (not a reimplemented semver evaluator) for
237 Version inputs and 27 Collection/ItemGroup/Item inputs:
large-number boundaries, malformed versions, length, Unicode whitespace,
parsed-object shapes, root IDs/metainfo, unknown fields, and nested
children. The original legacy serialization APIs are deliberately kept;
the strict SDK views are additive APIs. Thus the before column is
the original legacy view compared with upstream, not a regression in
its extension-retention contract.

| View and tested cases | Before legacy (d6d1f85, JS) | New SDK view |
| --- | ---: | ---: |
| Version, 237 | 85 | 0 |
| Collection, 25 | 25 | 0 |
| ItemGroup / Item, 2 | 2 | 0 |
| Total, 264 | 112 | 0 |

This independently generated corpus is not the original T4 audit
and does not prove every possible nested model field. Existing
document extension/normalization contracts and tests are retained.
Reproduce with the pinned upstream checkout and its dependencies:

```sh
node .github/scripts/compare-m8-sdk.cjs /path/to/postman-collection js m8-mismatches.json
```

New regression fixtures include exact large-component boundaries,
strict metadata and typed parsed-version object projections, full
Int64 getters and reset, and document root extension/null round trips.

All four targets independently produce 0/264 mismatches and pass
410/410 strict regression tests, strict builds, collection examples,
all-target checks and formatting. The added string boundary regression
failed on 2147483648 before the repair (406/407), and all tests pass
afterward.
