import OptimalDiscretizerProofs.Kernels.Smawk

/-!
# The axioms of the theorems about the Rust kernel

Each theorem may depend only on `propext`, `Classical.choice` and `Quot.sound`, as in `KMeans1D/Axioms.lean`.
-/

#print axioms OptimalDiscretizerProofs.Kernels.Smawk.smawk_spec
#print axioms OptimalDiscretizerProofs.Kernels.Smawk.smawk_leftmost
#print axioms OptimalDiscretizerProofs.Kernels.Smawk.smawk_float_total
