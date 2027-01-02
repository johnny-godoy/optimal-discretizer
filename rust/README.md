# Rust code

This directory holds the kernel of 1-D k-means in Rust, the check of its inputs, and the Python module that calls them.

| Crate | Content | Proof |
| --- | --- | --- |
| `kernels` | `optimal_starts`: the dynamic program, with SMAWK for each layer. | Charon and Aeneas translate the crate to `proofs/OptimalDiscretizerProofs/Kernels/Rust.lean`. `Kernels/Optimality.lean` proves that the result is optimal in exact arithmetic, and that the function does not fail on `f64`. No theorem bounds the rounding error. |
| `guards` | `check_shapes`: accepts exactly the sizes that the kernel can use. | Verus proves the contract of the function. |
| `binding` | The Python module `optimal_discretizer.domain.optimal_partition`, which maturin builds. It calls `check_shapes` and then the kernel. | None. It does no arithmetic, and the unit tests of Python cover it. |

Aeneas covers the kernel, because its theorem needs the mathematics of Mathlib. Verus covers the guard, because its
contract is integer arithmetic, which an SMT solver proves with no proof text.

## Check the code

- `just check` runs rustfmt and clippy. `Cargo.toml` and `clippy.toml` hold the lints.
- `just rust` runs the tests and builds the docs.
- `just verus` proves the contracts of `guards`. Download the Verus release that `.github/workflows/rust.yml` names, and
  put its directory on `PATH`.

## Change the kernel

1. Keep each function in the subset that Aeneas accepts: loops with indices, slices and `Vec`, and no early return
   inside a loop. Write no loop that reads a borrow of a struct of borrows.
2. Run `uv sync` to compile the kernel for Python, and run `just test`.
3. Run `just translate` after each change, also after a change of the format or of a comment. The translation records
   the lines of each function.
4. Run `just proofs`.
5. Commit the kernel and the translation together. The job `rust translation` of `proofs.yml` fails on an old
   translation.
