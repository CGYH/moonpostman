# Third-party notices

MoonPostman is an independent MoonBit implementation of the Postman Collection
v2.1 document format. The package does not redistribute source code, tests,
fixtures, examples, documentation or schemas copied from another project,
except the HTTP reason/detail data, generated MIME/signature tables, the
vendored encoding core and the generated Faker locale data identified below.
Observable behavior and public test fixtures were used as compatibility
references; no upstream JavaScript or npm dependency is linked or bundled.

## Reference implementation

| Project | Version | License | Role |
| --- | --- | --- | --- |
| [postmanlabs/postman-collection](https://github.com/postmanlabs/postman-collection) | 5.3.1, commit `42072b6c56ea9dc1c13406e974673151e8daa0b5` | Apache-2.0 | Compatibility target for the object model and exported type surface. |

The reference package identifies its author as **Postman Inc.** Its pinned
source tree includes the Apache License, Version 2.0, reproduced below, and no
`NOTICE` file. Postman and the reference project's names are used only to
identify the compatibility target; no endorsement or trademark license is
implied.

## Format specification

| Document | Source | Repository metadata |
| --- | --- | --- |
| Postman Collection v2.1 JSON schema | <https://schema.getpostman.com/json/collection/v2.1.0/collection.json> | Apache-2.0 in [postmanlabs/schemas](https://github.com/postmanlabs/schemas) metadata |

The schema document itself is **not redistributed**. The package refers only
to its public URL and format version. This avoids redistributing a document
for which the reviewed source snapshot did not provide a separate license file
to accompany the document itself. The repository metadata statement is not
represented here as a document-level legal certification.

## Reference reason table

| Project | Version | License | Role |
| --- | --- | --- | --- |
| [postmanlabs/http-reasons](https://github.com/postmanlabs/http-reasons) | 0.1.0 | Apache-2.0 | HTTP response reason names and detail text used by `Response.details()`. It is a Node dependency of the pinned reference implementation. |

The generated `src/request/http_reasons.mbt` contains 69 name/detail pairs copied
from the pinned `node_modules/http-reasons/db.json` (source SHA-256
`810a2ba346c9c4b94a821adcc89129a0c4a1626580f18d9419938634c5677df1`). The same
Apache-2.0 license text reproduced below applies to this data.

## Vendored encoding core

| Project | Version | License | Role |
| --- | --- | --- | --- |
| [LL728/moon_encoding](https://github.com/LL728/moon_encoding) | 0.3.0 | Apache-2.0; WHATWG encoding data BSD-3-Clause | WHATWG label and single-byte/multibyte decoder tables used by `Response.text`. |

The production core files, `LICENSE`, `LICENSE-WHATWG`, `README.md` and
`CHANGELOG.md` are vendored under `src/internal_encoding/`. The upstream
`cmd/` command-line package, which referenced `moonbitlang/x/fs`, is excluded;
the vendored core has no `moonbitlang/x` import and uses only the MoonBit core
`debug` package. The encoding tables are generated WHATWG data under
BSD-3-Clause; see the license files in that directory. No upstream
`postman-collection` JavaScript is bundled.

The vendored core covers WHATWG labels and codecs. `Response.text` adds a
generated iconv-lite 0.6.3 SBCS table set (80 unique tables, 345 keys) plus
alias/special-label handling (UTF-8/16/32, Shift_JIS, GBK, EUC-KR, Big5,
windows-125x, ISO-8859-x numeric aliases, Latin-1, US-ASCII, base64 and hex).
The generated table source is `src/internal_encoding/gen_iconv_sbcs.mbt`;
iconv-lite's MIT license is reproduced in `LICENSE-iconv-lite` in that
directory. All 413 audited decoder keys are reachable through the vendored core,
generated tables and alias/special-label handling; the R2/R3 four-target
consumers exercise real headers and the decoder table boundary. The response
UTF-16/32, CESU-8 and the eight DBCS decoder adaptations follow iconv-lite
0.6.3 (MIT, `LICENSE-iconv-lite`). Complete DBCS trie mappings and GB18030
ranges are generated into `src/internal_encoding/gen_iconv_dbcs.mbt` using
`.github/scripts/generate-iconv-dbcs.cjs`; no Node runtime is required.
Independent R2 differential results are documented in
`docs/t4-r2-differential.md`.

## MIME and file-signature data

| Project | Version | License | Role |
| --- | --- | --- | --- |
| [mime](https://github.com/broofa/mime) | 3.0.0 | MIT | Forward MIME type to extension table used by `contentInfo`. |
| [mime-format](https://github.com/postmanlabs/mime-format) | 2.0.2 | MIT | MIME type/format lookup and unknown-type guessing rules. |
| [file-type](https://github.com/sindresorhus/file-type) | 3.9.0 | MIT | 58 file-signature rules used when Content-Type is absent. |

The generated Moon tables live in `src/request/gen_mime_table.mbt` and
`src/request/gen_sniff_rules.mbt`; the source licenses are copied as
`src/request/LICENSE-mime`, `src/request/LICENSE-mime-format` and
`src/request/LICENSE-file-type`. The upstream `mime._extensions`
reverse table is not exposed by the SDK's content-info path; it is not used for
type classification. These tables are generated from the pinned reference
dependency versions and should be regenerated from those versions, not edited
by hand.

## Faker data

| Project | Version | License | Role |
| --- | --- | --- | --- |
| [@faker-js/faker](https://github.com/faker-js/faker) | 5.5.3 | MIT | English-locale generator data and formats used for the 114 V2 dynamic-variable keys. |

`src/property/dynamic_faker_data.mbt` is generated from the pinned Faker 5.5.3
English locale generators; the source license is copied as
`src/property/LICENSE-faker`. Previous fixed real-sample pools have been removed in favor of full finite
domains, constant default outputs, and procedural generators. This does not
by itself establish full semantic parity for every generator. The full 36-character alphanumeric alphabet is from Faker
5.5.3 `lib/random.js`. The full directory-path list is taken from the pinned
Postman Collection 5.3.1 `lib/superstring/dynamic-variables.js` (Apache-2.0;
reference license below). Phone, IPv4/IPv6, MAC, RGB and coordinate generation
now implements the relevant Faker 5.5.3 formats and numeric ranges using
injected random values, without JS runtime code. The full English name,
country, city, street, job-title, email/domain, commerce, company, hacker,
database, month/weekday, finance and lorem word definitions are vendored in
`src/property/dynamic_faker_locale_data.mbt`, reproducibly extracted from
Faker 5.5.3 by `.github/scripts/generate-faker-locale.cjs`; the source ordering
and duplicate entries are preserved for selection probabilities. City, street,
full-name, username, email, domain, URL and job-title composition follows the
corresponding default upstream generator branches. Company and product names,
catch phrases, business slogans, account numbers, credit card masks, and prices
are also composed from the source formats or full numeric ranges. Currency
symbols select from non-empty source entries, retaining duplicate weights.
Lorem text, random words, street addresses, hacker phrases, filenames, MIME
types and file extensions use the full source tables, default composition
branches and ordered MIME sets. Passwords draw uniformly from the default
ASCII word-character alphabet (including underscore); this avoids unbounded
rejection on a constant injected source. BIC, IBAN and Bitcoin fixture text
use the pinned finance format domains and IBAN checksum logic. The historical
user-agent format generator is ported from Faker 5.5.3 vendor/user-agent.js
(Jeffrey Mealo, MIT; based on Luka Pusic, Beer-Ware), with the original
notices preserved in src/property/LICENSE-user-agent.
UUID, boolean, semver,
locale, avatar and date keys also use injected sources. No JS runtime
or Faker package is linked at runtime. Date text uses a UTC `GMT+0000`
Date.toString shape because MoonBit core has no local-timezone API. The three
date generators use the original inclusive 1000ms minimum and 365-day or
one-day maximum. The argument-less image data URI preserves the historical
upstream SVG (undefined width/height, NaN coordinates, grey fill) while retaining
the existing MoonPostman five-draw injector call count. Phone/city and avatar
retain their established injected-source draw counts; equal random seeds do
not imply the same internal random stream across the runtimes.

## Runtime dependencies

The package depends on the MoonBit core library supplied by the MoonBit
toolchain and the vendored `src/internal_encoding` source and Faker data
described above. No registry dependency is declared for the encoding or Faker
data. The Node.js packages used by the reference implementation are not runtime
dependencies and are not redistributed here, except the generated encoding
tables and Faker locale data noted above. JavaScript execution and network
transport are outside this package's scope.

## Reference implementation license

The following is the complete license text from the pinned reference
implementation.

---

                                 Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION

   1. Definitions.

      "License" shall mean the terms and conditions for use, reproduction,
      and distribution as defined by Sections 1 through 9 of this document.

      "Licensor" shall mean the copyright owner or entity authorized by
      the copyright owner that is granting the License.

      "Legal Entity" shall mean the union of the acting entity and all
      other entities that control, are controlled by, or are under common
      control with that entity. For the purposes of this definition,
      "control" means (i) the power, direct or indirect, to cause the
      direction or management of such entity, whether by contract or
      otherwise, or (ii) ownership of fifty percent (50%) or more of the
      outstanding shares, or (iii) beneficial ownership of such entity.

      "You" (or "Your") shall mean an individual or Legal Entity
      exercising permissions granted by this License.

      "Source" form shall mean the preferred form for making modifications,
      including but not limited to software source code, documentation
      source, and configuration files.

      "Object" form shall mean any form resulting from mechanical
      transformation or translation of a Source form, including but
      not limited to compiled object code, generated documentation,
      and conversions to other media types.

      "Work" shall mean the work of authorship, whether in Source or
      Object form, made available under the License, as indicated by a
      copyright notice that is included in or attached to the work
      (an example is provided in the Appendix below).

      "Derivative Works" shall mean any work, whether in Source or Object
      form, that is based on (or derived from) the Work and for which the
      editorial revisions, annotations, elaborations, or other modifications
      represent, as a whole, an original work of authorship. For the purposes
      of this License, Derivative Works shall not include works that remain
      separable from, or merely link (or bind by name) to the interfaces of,
      the Work and Derivative Works thereof.

      "Contribution" shall mean any work of authorship, including
      the original version of the Work and any modifications or additions
      to that Work or Derivative Works thereof, that is intentionally
      submitted to Licensor for inclusion in the Work by the copyright owner
      or by an individual or Legal Entity authorized to submit on behalf of
      the copyright owner. For the purposes of this definition, "submitted"
      means any form of electronic, verbal, or written communication sent
      to the Licensor or its representatives, including but not limited to
      communication on electronic mailing lists, source code control systems,
      and issue tracking systems that are managed by, or on behalf of, the
      Licensor for the purpose of discussing and improving the Work, but
      excluding communication that is conspicuously marked or otherwise
      designated in writing by the copyright owner as "Not a Contribution."

      "Contributor" shall mean Licensor and any individual or Legal Entity
      on behalf of whom a Contribution has been received by Licensor and
      subsequently incorporated within the Work.

   2. Grant of Copyright License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      copyright license to reproduce, prepare Derivative Works of,
      publicly display, publicly perform, sublicense, and distribute the
      Work and such Derivative Works in Source or Object form.

   3. Grant of Patent License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      (except as stated in this section) patent license to make, have made,
      use, offer to sell, sell, import, and otherwise transfer the Work,
      where such license applies only to those patent claims licensable
      by such Contributor that are necessarily infringed by their
      Contribution(s) alone or by combination of their Contribution(s)
      with the Work to which such Contribution(s) was submitted. If You
      institute patent litigation against any entity (including a
      cross-claim or counterclaim in a lawsuit) alleging that the Work
      or a Contribution incorporated within the Work constitutes direct
      or contributory patent infringement, then any patent licenses
      granted to You under this License for that Work shall terminate
      as of the date such litigation is filed.

   4. Redistribution. You may reproduce and distribute copies of the
      Work or Derivative Works thereof in any medium, with or without
      modifications, and in Source or Object form, provided that You
      meet the following conditions:

      (a) You must give any other recipients of the Work or
          Derivative Works a copy of this License; and

      (b) You must cause any modified files to carry prominent notices
          stating that You changed the files; and

      (c) You must retain, in the Source form of any Derivative Works
          that You distribute, all copyright, patent, trademark, and
          attribution notices from the Source form of the Work,
          excluding those notices that do not pertain to any part of
          the Derivative Works; and

      (d) If the Work includes a "NOTICE" text file as part of its
          distribution, then any Derivative Works that You distribute must
          include a readable copy of the attribution notices contained
          within such NOTICE file, excluding those notices that do not
          pertain to any part of the Derivative Works, in at least one
          of the following places: within a NOTICE text file distributed
          as part of the Derivative Works; within the Source form or
          documentation, if provided along with the Derivative Works; or,
          within a display generated by the Derivative Works, if and
          wherever such third-party notices normally appear. The contents
          of the NOTICE file are for informational purposes only and
          do not modify the License. You may add Your own attribution
          notices within Derivative Works that You distribute, alongside
          or as an addendum to the NOTICE text from the Work, provided
          that such additional attribution notices cannot be construed
          as modifying the License.

      You may add Your own copyright statement to Your modifications and
      may provide additional or different license terms and conditions
      for use, reproduction, or distribution of Your modifications, or
      for any such Derivative Works as a whole, provided Your use,
      reproduction, and distribution of the Work otherwise complies with
      the conditions stated in this License.

   5. Submission of Contributions. Unless You explicitly state otherwise,
      any Contribution intentionally submitted for inclusion in the Work
      by You to the Licensor shall be under the terms and conditions of
      this License, without any additional terms or conditions.
      Notwithstanding the above, nothing herein shall supersede or modify
      the terms of any separate license agreement you may have executed
      with Licensor regarding such Contributions.

   6. Trademarks. This License does not grant permission to use the trade
      names, trademarks, service marks, or product names of the Licensor,
      except as required for reasonable and customary use in describing the
      origin of the Work and reproducing the content of the NOTICE file.

   7. Disclaimer of Warranty. Unless required by applicable law or
      agreed to in writing, Licensor provides the Work (and each
      Contributor provides its Contributions) on an "AS IS" BASIS,
      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
      implied, including, without limitation, any warranties or conditions
      of TITLE, NON-INFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A
      PARTICULAR PURPOSE. You are solely responsible for determining the
      appropriateness of using or redistributing the Work and assume any
      risks associated with Your exercise of permissions under this License.

   8. Limitation of Liability. In no event and under no legal theory,
      whether in tort (including negligence), contract, or otherwise,
      unless required by applicable law (such as deliberate and grossly
      negligent acts) or agreed to in writing, shall any Contributor be
      liable to You for damages, including any direct, indirect, special,
      incidental, or consequential damages of any character arising as a
      result of this License or out of the use or inability to use the
      Work (including but not limited to damages for loss of goodwill,
      work stoppage, computer failure or malfunction, or any and all
      other commercial damages or losses), even if such Contributor
      has been advised of the possibility of such damages.

   9. Accepting Warranty or Additional Liability. While redistributing
      the Work or Derivative Works thereof, You may choose to offer,
      and charge a fee for, acceptance of support, warranty, indemnity,
      or other liability obligations and/or rights consistent with this
      License. However, in accepting such obligations, You may act only
      on Your own behalf and on Your sole responsibility, not on behalf
      of any other Contributor, and only if You agree to indemnify,
      defend, and hold each Contributor harmless for any liability
      incurred by, or claims asserted against, such Contributor by reason
      of your accepting any such warranty or additional liability.

   END OF TERMS AND CONDITIONS
