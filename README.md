# MoonPostman

MoonPostman is a pure MoonBit object model for Postman Collection v2.1. It
constructs, edits, traverses and serializes collection documents without sending
requests or executing scripts.

The compatibility target is `postmanlabs/postman-collection` 5.3.1 at commit
`42072b6c56ea9dc1c13406e974673151e8daa0b5`. The implementation is independent
MoonBit source; the upstream JavaScript project and its npm dependencies are not
redistributed, except the vendored encoding core identified in
[THIRD_PARTY.md](THIRD_PARTY.md).

## Features

- The 32 public object-model types, including `Collection`, `Item`, `ItemGroup`,
  `Request`, `Response`, `Url`, `RequestAuth` and property/variable lists.
- Ordered property lists with identity and name lookup, multiple values,
  disabled entries, mutation tracking and parent links.
- Layered variable scopes and deterministic `{{name}}` substitution.
- Nested folders, request traversal, deep lookup, authentication/event
  inheritance and protocol profile behavior.
- Deterministic JSON encoding, explicit parse errors and retained extension
  fields, including nested null and Unicode values.
- Standard v2.1 authentication type identifiers and custom type preservation.
- Byte-array, base64, percent-codec, content metadata and response helpers.
- All 118 dynamic variable keys: the four basic host/time keys plus 114
  Faker 5.5.3 English-locale data/format keys with injectable clock, random
  unit and UUID generators. Host generation follows pinned SDK draw order;
  injected sources can opt into the same behavior with `sdk_draws=true`.
  See [V2 differential audit](docs/t4-v2-generators.md).

The supported backends are `wasm`, `wasm-gc`, `js` and `native`. The library
uses the MoonBit core library plus the vendored encoding/Faker data described
in THIRD_PARTY.md.

## Install

From [mooncakes.io](https://mooncakes.io/docs/CGYH/moonpostman):

```sh
moon add CGYH/moonpostman@0.1.2
```

Import the packages used by your program in its `moon.pkg`:

```moonbit
import {
  "CGYH/moonpostman/src" @moonpostman,
  "CGYH/moonpostman/src/request",
}
```

For a source checkout, run commands from the repository root:

```sh
moon update
moon check --target all --deny-warn
moon test --target native --deny-warn
```

## Example

The complete runnable example is [`examples/collection/main.mbt`](examples/collection/main.mbt).
Its package configuration is in [`examples/collection/moon.pkg`](examples/collection/moon.pkg).

```moonbit
fn main {
  let collection = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("greeting-api"),
        "name": Json::string("Greeting API"),
      }),
      "item": Json::array([
        Json::object({
          "id": Json::string("say-hello"),
          "name": Json::string("Say hello"),
          "request": Json::object({
            "method": Json::string("POST"),
            "url": Json::string("https://example.com/greet?locale=en"),
          }),
        }),
      ]),
    }),
  )
  let document = @moonpostman.collection_to_canonical_json(collection)
  let parsed = @moonpostman.parse_json(document) catch {
    _ => abort("invalid collection JSON")
  }
  let round_trip = @moonpostman.collection_to_canonical_json(
    @request.Collection::new(parsed),
  )
  if document != round_trip {
    abort("collection round trip is not deterministic")
  }
  println(collection.one_deep("Say hello").unwrap().id().unwrap())
}
```

Run the full repository example on any supported backend:

```sh
moon run examples/collection --target native
moon run examples/collection --target wasm
moon run examples/collection --target wasm-gc
moon run examples/collection --target js
```

Expected output:

```text
requests=1
query=locale=en&draft=1
collection=Greeting API
```

The URL values are data only. Running the example makes no network request.
For deterministic round trips of generated documents, use explicit collection,
folder and item IDs. Constructors can generate deterministic IDs when an input
omits them, but those generated IDs differ between separate construction runs.

## Serialization

- `canonical_json` orders every object's keys lexicographically.
- `canonical_json_ordered` puts declared keys first and orders remaining keys.
- `collection_to_canonical_json` uses the Collection root field order.
- `parse_json` exposes the core parser's error rather than returning an empty
  object; duplicate keys use the last value.
- `Collection::from_document_json` validates external document structure and
  reports the field path for a missing `info`/`name`, invalid item/request
  shape or non-string HTTP method. Use it for untrusted documents rather than
  permissive `Collection::new` construction.
- `Collection::to_document_json`, `Request::to_document_json` and
  `Response::to_document_json` preserve explicit nulls and represented
  document extensions. `collection_to_canonical_json` uses the same
  document-preserving projection. `Request::to_sdk_json` is the upstream-style
  normalized view for callers that need it.
- `Collection::to_sdk_json`, `ItemGroup::to_sdk_json`, `Item::to_sdk_json` and
  `Version::to_sdk_json` provide upstream-style SDK projections independent
  of the legacy/document extension views. Collection metadata follows the
  upstream root/info layout. Version supports all semver safe integers; use
  `major_int64`, `minor_int64`, or `patch_int64` when a component exceeds
  Int32 (the legacy getter returns None rather than wrapping).
- For upstream-compatible variable resolution of Collection, ItemGroup,
  Item, Request and Response, use `to_sdk_object_resolved`. It resolves the
  live SDK view, including the upstream behavior of an unparented Request;
  `to_object_resolved` retains the legacy model view and parent linkage.
- `Response::to_sdk_json` is the strict fixed-SDK projection: it omits unknown
  model extensions, nests underscore metadata under `_`, and never emits
  `_details`. `Response::to_json` keeps the pre-existing extension-retaining
  behavior for old callers. Construct an already-acquired response with
  `NodeResponse::new(...)` and `Response::from_node(...)`; the adapter accepts
  headers, status code/text, elapsed time, raw body bytes and cookies without
  requiring the caller to precompute the text body, stream, size or status.
  `Response::stream_bytes` returns the original Buffer bytes unchanged.
- Unknown fields retained by a model are preserved. This is a deliberate
  extension-retention contract, not a claim of byte-for-byte identity with the
  JavaScript implementation.

## Scope and compatibility

For six intentionally different historical assertions, see
[historical compatibility replay](docs/t4-historical-compatibility.md).
SDK defaults remain fixed-reference compatible where documented; explicit options recover
the older empty-list, folded-header, literal-dynamic, certificate-source
and script-source behaviors. The existing URL full-glob methods are retained;
use the additive [strict SDK pattern methods](docs/t4-sdk-url-pattern.md)
for the fixed reference’s first-star regexp semantics.

MoonPostman is a data model, not an execution engine. It intentionally does not
provide:

- JavaScript execution of `Script.exec` (scripts and events remain data);
- network transport or file-system integration;
- real OAuth authorization, callback or token-refresh flows;
- `postman-runtime`.

See [the compliance matrix](docs/compliance.md) for the complete 37-file,
1,222-static-declaration accounting, the independently verified nodeIt and
dynamic declaration supplements, and the meanings of `MIGRATED`,
`DIFFERENT`, `OUT_OF_SCOPE` and `UPSTREAM_SKIPPED`. `DIFFERENT` is not a passing
compatibility claim.

## Development

```sh
moon fmt --check
moon check --target all --deny-warn
moon build --target native --deny-warn
moon test --target native --deny-warn
```

The CI matrix repeats build, check, tests and the example for all four targets.
Detailed local verification is in [docs/acceptance.md](docs/acceptance.md).

## License and attribution

MoonPostman is licensed under [Apache-2.0](LICENSE).

Copyright 2026 CGYH.

Reference implementation, schema and dependency redistribution decisions are
recorded in [THIRD_PARTY.md](THIRD_PARTY.md).
