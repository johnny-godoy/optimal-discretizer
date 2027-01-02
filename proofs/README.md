# Proofs

This directory holds the Lean 4 proofs of the exact mathematical claims of optimal-discretizer, and one paper for each
topic. A claim in the code or the docs that says "optimal", "minimal" or "exact" must have a proof here. The rules for
this directory are in `.claude/rules/proofs.md`.

## Topics

| Topic | Claim | Lean | Paper |
| --- | --- | --- | --- |
| `KMeans1D` | `optimal_starts` returns a partition whose cost is at most the k-means objective of every clustering of the sorted values, in exact arithmetic: SMAWK, the dynamic program, total monotonicity and contiguity. | `OptimalDiscretizerProofs/KMeans1D/` | `papers/kmeans-1d/paper.typ` |
| `Kernels` | The Rust function `optimal_starts` of `rust/kernels` returns a partition whose cost is at most the k-means objective of every clustering of the sorted values, in exact arithmetic. It does not fail on `f64`. | `OptimalDiscretizerProofs/Kernels/` | `papers/kmeans-1d/paper.typ` |

## Layout

- `lakefile.toml`, `lean-toolchain` and `lake-manifest.json` pin one Lean release for all topics. A topic that needs
  Mathlib adds it to `lakefile.toml`, pinned to the release that matches `lean-toolchain`.
- `OptimalDiscretizerProofs/<Topic>/` holds the Lean files of a topic, with `Axioms.lean`, which prints the axioms of the main
  theorems.
- `OptimalDiscretizerProofs.lean` imports every topic file.
- `OptimalDiscretizerProofs/Kernels/Rust.lean` is the translation of `rust/kernels`. Do not edit it: `translate.sh` writes it.
- `vendor/aeneas/` holds the Lean library that the translation imports (`vendor/aeneas/README.md`).
- `papers/style.typ` is the Typst style that all papers share. `papers/<topic>/paper.typ` is the paper of a topic.

CI runs `lake build` and translates `rust/kernels` again when the Lean files, the pins or the Rust kernel change
(`.github/workflows/proofs.yml`).

## Check the proofs

Install [elan](https://github.com/leanprover/elan), the Lean version manager. If elan is not available, install the
release of `lean-toolchain` from the Lean release page and put its `bin` directory on `PATH`. Run
`lake exe cache get` in `proofs/` to download the Mathlib cache, then run `just proofs`. Do not build Mathlib from
source: it takes hours.

`just proofs` runs `lake build` and reads its log. It fails if a theorem uses `sorry` or an axiom other than `propext`,
`Classical.choice` and `Quot.sound`. It also fails on a warning of a Lean file of this repository, because a linter of
Mathlib gives a warning for a proof that the next release can break. `.claude/rules/lean.md` has the rules for the code.

## Translate the Rust kernel

Build Charon and Aeneas with [Nix](https://nixos.org/), at the commit of the vendored library:

```bash
nix build "github:michaeljancsy/aeneas/$(cat proofs/vendor/aeneas/COMMIT)#aeneas" --out-link aeneas
CHARON="$PWD/aeneas/bin/charon" AENEAS="$PWD/aeneas/bin/aeneas" just translate
```

## Build a paper

Run `just docs`. The docs build compiles each `papers/<topic>/paper.typ` into `docs/proofs/<topic>.pdf`.

## Add a topic

1. Add `OptimalDiscretizerProofs/<Topic>/` with the Lean files, and one `import` for each file in `OptimalDiscretizerProofs.lean`.
2. Add `papers/<topic>/paper.typ` and `references.yml`. Start with `#import "/style.typ": *`.
3. Add a row to the table above, and a docs page `docs/<topic>-proof.md`.
