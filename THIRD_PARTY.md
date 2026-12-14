# Third-party notices

This package is an independent MoonBit implementation of the Postman
Collection v2.1 document format. It contains no source code, test, fixture or
documentation file copied from any other project.

## Reference implementation

| Project | Version | License | Role |
| --- | --- | --- | --- |
| [postmanlabs/postman-collection](https://github.com/postmanlabs/postman-collection) | 5.3.1, commit `42072b6c56ea9dc1c13406e974673151e8daa0b5` | Apache-2.0 | Compatibility target: public behaviour of the object model and the exported type surface. |

The reference implementation is read only to determine observable behaviour.
Its source, tests, examples and documentation are not part of this package.

## Format specification

| Document | Source | License declared upstream |
| --- | --- | --- |
| Postman Collection v2.1 JSON schema | <https://schema.getpostman.com/json/collection/v2.1.0/collection.json> | Apache-2.0 (repository metadata of [postmanlabs/schemas](https://github.com/postmanlabs/schemas)) |

The schema document itself is not redistributed in this package; the package
refers to its public URL and the format version it identifies.

## Dependencies

This package depends only on the MoonBit core library, which ships with the
MoonBit toolchain. The Node.js packages used by the reference implementation
are not redistributed here in any form.
