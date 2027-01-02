# Renames

A rename changes a name everywhere it is used, in the same change. Agents tend to keep the old name alive to make the
diff smaller: an alias, or a convenience property. Each one leaves the code with two names for one thing, or with a
name that no longer says what the value is. The size of a diff is never a reason to keep a worse API. Split a large
change into commits instead (`commits-and-prs.md`, `Large-Commit`).

- Change every caller of a renamed name in the same pull request: `src/`, the tests, the docs, the benchmarks, the
  scripts, the Rust crates, the Lean proofs and the tables of the papers.
- Do not add a property, an alias or a wrapper that gives the old name to the new value. A public member needs a use
  that the API does not already serve, and a name that says what it returns.
- Read a list where it is used. Write `candidates[0]` after the check, or unpack a list of one item with
  `(candidate,) = candidates`, so that the reader sees the assumption.
- From version 1.0.0, a public name is the one exception, because the code of users holds it
  (`changelog-and-versioning.md`).
- If the meaning of a value changes, rename it. Do not keep a name and explain its new meaning in a comment.
- A function of `rust/kernels` has one name in Rust, in Lean, in the binding and in the stub. Rename it in all four, and
  run `just translate`.

## Guards

| Guard | What it catches |
| --- | --- |
| `tests/api/public_api.json` | Every new, renamed or removed public member. Review the diff of the snapshot for an alias. |
| `tests/contract/test_kernel_translation.py` | A kernel with another name or another parameter in Rust, Lean, the binding or the stub. |

No tool sees every alias. Before you finish a rename, search for the old name (`rg -n "<old name>"`) over the whole
repository, and read each match.
