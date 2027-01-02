import OptimalDiscretizerProofs.Kernels.Optimality

/-!
# The hypotheses of the kernel theorems can hold together

A theorem whose hypotheses contradict each other is true and says nothing. This file applies the two main theorems
about the Rust function `optimal_starts` to the values `0, 1, 2` and two intervals. Each result has no hypothesis, so
the hypotheses of the applied theorem hold for that input.
-/

open Aeneas Aeneas.Std Result

namespace OptimalDiscretizerProofs.Kernels.Witnesses

open optimal_discretizer_kernels
open Optimality
open Smawk (returns_of_spec)

/-- A slice of at most six items. -/
def smallSlice {Item : Type} (items : List Item) (hsmall : items.length ≤ 6) : Slice Item :=
  ⟨items.length, .fromList items, by scalar_tac⟩

theorem smallSlice_val {Item : Type} (items : List Item) (hsmall : items.length ≤ 6) :
    (smallSlice items hsmall).val = items := Data.ListN.ListN.from_to_inverse

/-- The starts of two intervals. -/
def starts : Slice Usize := smallSlice (List.replicate 2 0#usize) (by simp)

/-- The choices of two layers for three values. -/
def choices : Slice Usize := smallSlice (List.replicate 6 0#usize) (by simp)

/-- The real numbers `0, 1, 2`. -/
noncomputable def realValues : Slice (WithTop ℝ) :=
  smallSlice ((List.range 3).map fun t => (((t : ℕ) : ℝ) : WithTop ℝ)) (by simp)

/-- Three numbers of the type `f64`. -/
def floatValues : Slice Float := smallSlice (List.replicate 3 (Float.ofBits 0)) (by simp)

theorem starts_length : starts.val.length = 2 := by simp [starts, smallSlice_val]
theorem choices_length : choices.val.length = 6 := by simp [choices, smallSlice_val]
theorem floatValues_length : floatValues.val.length = 3 := by simp [floatValues, smallSlice_val]

/-- `optimal_starts_optimal` applies to the real numbers `0, 1, 2` and two intervals. -/
theorem optimal_witness : ∃ result, optimal_starts exactScalar realValues choices starts = ok result := by
  obtain ⟨result, hresult, _⟩ := returns_of_spec (optimal_starts_optimal (fun t => (t : ℝ)) Nat.mono_cast
    (count := 3) (interval_count := 2) (smallSlice_val _ _) starts_length choices_length (by omega) (by omega)
    (by scalar_tac))
  exact ⟨result, hresult⟩

/-- `optimal_starts_float_total` applies to three numbers and two intervals. -/
theorem float_witness :
    ∃ result, optimal_starts F64.Insts.Optimal_discretizer_kernelsScalar floatValues choices starts = ok result :=
  optimal_starts_float_total _ _ _ (by rw [starts_length]; omega)
    (by rw [starts_length, floatValues_length]; omega) (by rw [choices_length, starts_length, floatValues_length])
    (by rw [floatValues_length]; scalar_tac)

end OptimalDiscretizerProofs.Kernels.Witnesses
