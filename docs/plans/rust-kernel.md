# Plan: run the Rust kernel in the package

<goal>
The package runs the Rust kernel `rust/kernels` instead of the Cython kernel, and a Lean theorem about the translated Rust
code replaces the model that a person wrote from the Cython code. The reason: a proof of a hand-written model says
nothing about a mistake in the copy, and a proof of the translation does.
</goal>

<context>
- `rust/kernels` holds the full kernel. Its results are bit-identical to those of the Cython kernel on random inputs.
- `proofs/OptimalDiscretizerProofs/Kernels/Optimality.lean` proves the translated `optimal_starts`. With `WithTop ℝ` as
  the number, no clustering costs less than its result (`optimal_starts_optimal`). With `f64`, it does not fail for the
  inputs that `shapes_fit` accepts (`optimal_starts_float_total`).
- `rust/guards` holds `check_shapes`, which Verus proves. Its condition `shapes_fit` is what both theorems assume.
- The repository `johnny-godoy/EBaMl` has the same architecture with a finished binding. Read its `rust/binding`, its
  `proofs/EBaMlProofs/Kernels/` and its `wheels.yml` before you start step 1.
</context>

<steps>

1. **Add the binding.** Add the crate `rust/binding` with PyO3. It calls `check_shapes`, releases the GIL and calls the
   kernel. Let NumPy allocate `choices` in Python, so that a workspace that does not fit raises `MemoryError`. Rust
   aborts the process when a `Vec` does not fit.
2. **Change the build.** Replace meson-python with maturin in `pyproject.toml`, delete `optimal_partition.pyx` and the
   `meson.build` files, and adapt `wheels.yml`, `.gitattributes`, `conftest.py` and the scripts
   `editable_imports.py`, `lint_imports.py`, `check_distributions.py` and `smoke_install.py`.
3. **Update the text.** Point the paper, `docs/kmeans-1d-proof.md`, `CLAUDE.md` and the docstrings to the Rust kernel,
   and add a changelog fragment.

</steps>

<done_when>
`just check`, `just test`, `just test-docs`, `just rust`, `just verus`, `just proofs` and `just docs` pass, the wheels
build on each platform, and no file names Cython. The Rust kernel takes at most 20 % more time than the Cython kernel
for 1,000 values or more.
</done_when>
