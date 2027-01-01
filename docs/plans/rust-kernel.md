# Plan: run the Rust kernel in the package

<goal>
The package runs the Rust kernel `rust/kernels` instead of the Cython kernel, and a Lean theorem about the translated Rust
code replaces the model that a person wrote from the Cython code. The reason: a proof of a hand-written model says
nothing about a mistake in the copy, and a proof of the translation does.
</goal>

<context>
- `rust/kernels` holds the full kernel. Its results are bit-identical to those of the Cython kernel on random inputs.
- `proofs/OptimalDiscretizerProofs/Kernels/Smawk.lean` proves that the Rust `smawk` computes what
  `KMeans1D.Smawk.smawk` computes, and that it does not fail on `f64`. Follow its style for the other functions.
- `rust/guards` holds `check_shapes`, which Verus proves. Its condition `shapes_fit` is what the theorem of step 1
  assumes.
- The repository `johnny-godoy/EBaMl` has the same architecture with a finished binding. Read its `rust/binding`, its
  `proofs/EBaMlProofs/Kernels/` and its `wheels.yml` before you start step 2.
</context>

<steps>

1. **Prove `optimal_starts`.** Prove that the translated functions `value_boundaries`, `first_layer`, `store_costs`,
   `column_range`, `next_layer`, `walk_back` and `optimal_starts` compute `codeLayer` and `codeStarts` of
   `KMeans1D/Model.lean`, with `WithTop ℝ` as the number. Then apply `codeStarts_le_clusterCost`. Prove also that
   `optimal_starts` does not fail on `f64` for the inputs that `shapes_fit` accepts.
2. **Add the binding.** Add the crate `rust/binding` with PyO3. It calls `check_shapes`, releases the GIL and calls the
   kernel. Let NumPy allocate `choices` in Python, so that a workspace that does not fit raises `MemoryError`. Rust
   aborts the process when a `Vec` does not fit.
3. **Change the build.** Replace meson-python with maturin in `pyproject.toml`, delete `optimal_partition.pyx` and the
   `meson.build` files, and adapt `wheels.yml`, `.gitattributes`, `conftest.py` and the scripts
   `editable_imports.py`, `lint_imports.py`, `check_distributions.py` and `smoke_install.py`.
4. **Update the text.** Point the paper, `docs/kmeans-1d-proof.md`, `CLAUDE.md` and the docstrings to the Rust kernel,
   and add a changelog fragment.

</steps>

<done_when>
`just check`, `just test`, `just test-docs`, `just rust`, `just verus`, `just proofs` and `just docs` pass, the wheels
build on each platform, and no file names Cython. The Rust kernel takes at most 20 % more time than the Cython kernel
for 1,000 values or more.
</done_when>
