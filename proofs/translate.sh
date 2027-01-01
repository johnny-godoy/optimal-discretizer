#!/usr/bin/env bash
# Translate the kernel of rust/kernels to Lean. Charon writes the LLBC of the crate, and Aeneas writes
# proofs/OptimalDiscretizerProofs/Kernels/Rust.lean from it. CHARON and AENEAS name the two programs: the Aeneas of the
# commit in proofs/vendor/aeneas/COMMIT, and the Charon of its charon-pin. Nix builds both:
#   nix build "github:michaeljancsy/aeneas/$(cat proofs/vendor/aeneas/COMMIT)#aeneas"
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
llbc_directory="$(mktemp -d)"
trap 'rm -rf "$llbc_directory"' EXIT
(cd "$root/rust/kernels" && "${CHARON:-charon}" cargo --preset=aeneas --dest-file "$llbc_directory/Rust.llbc")
"${AENEAS:-aeneas}" -backend lean -loops-to-rec -dest "$root/proofs/OptimalDiscretizerProofs/Kernels" \
  "$llbc_directory/Rust.llbc"
