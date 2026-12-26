# T4 historical compatibility replay

The historical release commit is
`288f14d3b71a4c251dbbaef689b3117993e53f25`. Its 21 test files were
copied byte-for-byte into a temporary worktree of the cumulative T4
repair implementation. We verified each historical blob hash against
Git before running the tests; no old assertion was changed.

The six remaining failures reproduce the previous T4 count (305/311).
They are **directly contradictory contracts**, not six unexplained
regressions: each old assertion requests the opposite of the fixed
Postman Collection 5.3.1 reference behavior. The actual upstream
witnesses are executable in
`.github/scripts/verify-historical-contracts.cjs`.

| Old test (file) | Historical expectation | Fixed upstream default | Explicit compatibility option |
|---|---|---|---|
| request body empty string (query_test.mbt) | absent urlencoded list | present empty list | `body.urlencoded(legacy_empty_absent=true)` |
| header parse unfolds continuation (header_test.mbt) | unfold continuation | ignore continuation | `Header::parse(text, legacy_unfold=true)` |
| encoding utilities dynamic preservation (encoding_test.mbt) | leave built-in tokens literal | resolve dynamic variables | `list.replace(text, preserve_dynamic=true)` |
| certificate absent sources (content_test.mbt) | omit absent key/cert/pfx | JSON contains empty source objects | `certificate.to_legacy_json()` |
| script src precedence (auth_script_test.mbt) | hide old exec and isEmpty true | retains exec, isEmpty false | `script.exec(legacy_src_wins=true)`, `script.is_empty(legacy_src_wins=true)` |
| variable list faker preservation (variable_list_test.mbt) | leave GUID/timestamp literal | resolve GUID/timestamp | `list.replace(text, preserve_dynamic=true)` |

The strict SDK defaults are intentionally kept: changing them back
would make the new fixed-reference regressions fail. Callers explicitly
requesting historical semantics can now opt in without modifying the
current visible model or weakening certificate-material redaction.
A new regression exercises the historical variants and the current
defaults. This is a migration aid, not a claim that the unmodified
old tests pass unchanged with the default interface.

Reproduction (the old test replay intentionally exits nonzero):
```sh
node .github/scripts/verify-historical-contracts.cjs /path/to/postman-collection
.github/scripts/replay-historical-tests.sh 288f14d js
```

The script runs only from an isolated temporary worktree of the current
committed revision. It does not overwrite any tests in the working
checkout.

Verified on MoonBit 0.1.20261218 / moonc 1.0.0-rc3+59b6157b9:
historical control 288f14d on JS was 311/311. Replaying its unchanged
test files on 3473f71 produced exactly the same six failures, 305/311,
on JS, Native, Wasm and Wasm-GC. The current suite with the explicit
compatibility regression independently passes 414/414 on all four,
strict builds, collection examples, all-target checks and formatting.
