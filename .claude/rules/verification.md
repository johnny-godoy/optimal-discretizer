# Verification of the implementation

The Lean proofs (`proofs.md`) cover the mathematics of the algorithm and the Rust kernel. Code around them can break a
promise that no test finds: a check of the inputs that accepts one input too many, or an index that overflows. Verus
proves contracts of Rust code. Use it for the safety and the refinement of the code itself. `rust/README.md` says what
each tool proves.

## When to add a contract

- A check that establishes a hypothesis of a Lean theorem (a length, a bound, an order) needs a Verus contract that
  says the check is exact. Put it in `rust/guards`, and call it from `rust/binding`. A check in the binding alone is
  unproved, so the theorem has a gap at its first step.
- Index arithmetic on flat arrays in Rust (`row * width + column`) outside the kernel belongs in `rust/guards`, with a
  contract that each value lands at its place and that no index overflows.

## Write the contracts

- Write the code inside `verus!`. Give no function a precondition (`requires`), because the binding that calls it is
  not verified: return an error or `None` for an input that the function cannot use.
- Call a lemma of `vstd` by its full path inside a `proof` block. A normal build erases proof code, so a `use` of a
  lemma fails there.
- Mark a trigger with `#[trigger]` when Verus warns that it chose one with low confidence.
- Keep the Verus release, `vstd` in `rust/guards/Cargo.toml`, `Cargo.lock` and `rust-toolchain.toml` equal. Change the
  four in one commit, with `VERUS_RELEASE`, `VSTD_VERSION` and `RUST_TOOLCHAIN` of `scripts/check_verus.py`. The
  `vstd` version of a release is in `source/cargo-verus/toolchain-manifests/` of the Verus repository. The
  `check-verus-pins` hook fails if one of them differs.

## Check

1. Run `just verus`. CI runs it in `rust.yml`.
2. Prove each new contract: break the code (`<=` to `<`, a dropped condition), watch the verifier fail, and restore the
   code (`bug-fixes.md`).
3. Add a unit test that checks the same contract on samples, so that `cargo test` finds a fault without Verus.
4. If the network blocks the download of Verus, read the environment documentation, report the blocked host, and say
   which check you could not run. Do not report a proof that did not run.
