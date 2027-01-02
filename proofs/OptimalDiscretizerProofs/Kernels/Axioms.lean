import OptimalDiscretizerProofs.Kernels.Witnesses

/-!
# The axioms of the theorems about the Rust kernel

Each theorem may depend only on `propext`, `Classical.choice` and `Quot.sound`, as in `KMeans1D/Axioms.lean`.
-/

#print axioms OptimalDiscretizerProofs.Kernels.Smawk.smawk_spec
#print axioms OptimalDiscretizerProofs.Kernels.Smawk.smawk_leftmost
#print axioms OptimalDiscretizerProofs.Kernels.Smawk.smawk_float_total
#print axioms OptimalDiscretizerProofs.Kernels.OptimalStarts.optimal_starts_spec
#print axioms OptimalDiscretizerProofs.Kernels.Optimality.optimal_starts_optimal
#print axioms OptimalDiscretizerProofs.Kernels.Optimality.optimal_starts_float_total
#print axioms OptimalDiscretizerProofs.Kernels.Witnesses.optimal_witness
#print axioms OptimalDiscretizerProofs.Kernels.Witnesses.float_witness
