# T4 V6: strict SDK current-object resolution

Reference: Postman Collection 5.3.1 at
`42072b6c56ea9dc1c13406e974673151e8daa0b5`, particularly
Property.toObjectResolved and VariableList.substitute.

The reference resolves its own SDK serialization, drops only a top-level
variable array, selects the first actual VariableList on the requested
scope/owner/ancestor chain, then considers ancestor lists and overrides
in priority order. An Item, Request, Response or folder's incidental
document variable array does not construct a VariableList. An Item's
Request is not parented by the JS constructor even though MoonPostman
attaches it for its established model interfaces. A strict no-argument
Request resolution therefore raises unless explicitly parented or a
scope is provided; ignoreOwnVariables bypasses that requirement.

MoonPostman's legacy resolution is a document/model operation on the
current extension-retaining to_json view, and callers already rely on
its automatic Request-to-Item parent linkage. The additive
`to_sdk_object_resolved` methods on Collection, ItemGroup, Item, Request
and Response use the corresponding strict M8 projections, while still
reading the live current variables and preserving the existing typed
scope/override/dynamics arguments. Request.set_parent is recognized as
an explicit SDK-side parent link. Incidental raw variable arrays on
Item/Request/Response are no longer eligible variable sources, as with
folders; they remain represented in the document model.
The shared resolution helper also no longer removes a variable array
from a caller-owned JSON map.

## Independent checks

`.github/scripts/compare-v6-resolution.cjs` compares actual results from
the fixed upstream constructor, including thrown-error outcomes. There
are 240 cases (12 variable/ownership setups × 5 model types × 4
invocation modes: no argument, overrides, explicit scope, ignore-own).
It covers competing disabled duplicates, recursive variables and cycles,
null/zero/false/empty values, missing variables, document-only metadata,
Unicode, and nested response/request/body/header/URL fields.

The prior legacy view differed on 240/240 of these deliberately
extension-rich cases (including 60/60 no-argument cases). The new
strict SDK-view comparison eliminates these differences. The legacy
view is intentionally still available; the figures do not claim that
legacy extension-preserving output itself became the strict SDK output.

Run against a checkout with the fixed upstream dependencies:

```sh
node .github/scripts/compare-v6-resolution.cjs /path/to/postman-collection js v6-mismatches.json
```

The harness rejects incomplete or duplicate rows and compares JSON
object structure and error outcomes. This corpus is independent of
the historical T4 audit. Regression tests also verify explicit
Request parent assignment, changing collection variables after
construction, and non-mutating removal of a variable array from the
resolution reference.

All four targets (JS, Native, Wasm and Wasm-GC) report 0/240
differences, including 0/60 no-argument differences per target.
Each passes 413/413 strict regression tests, strict builds, collection
example execution, all-target checks and format checks.
