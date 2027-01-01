import OptimalDiscretizerProofs.Kernels.SmawkChoice
import OptimalDiscretizerProofs.KMeans1D.Model

/-!
# What the Rust function `optimal_starts` computes

`Arithmetic` holds the operations of a type of numbers as plain functions. The definitions of this file are the program
of `rust/kernels` with plain functions in place of arrays: `sums`, `squares`, `intervalCost`, `matrixEntry`,
`layerCost` and `layerChoice`. They fix no type of number. `Kernels/OptimalStarts.lean` proves that the Rust code
computes them.
-/

namespace OptimalDiscretizerProofs.Kernels.Program

open Aeneas Aeneas.Std
open optimal_discretizer_kernels
open OptimalDiscretizerProofs.KMeans1D.Smawk (smawk)
open OptimalDiscretizerProofs.KMeans1D.Model (indices mem_indices)

/-- The operations of the trait `Scalar` of the Rust code. -/
structure Arithmetic (Number : Type) where
  zero : Number
  infinity : Number
  fromCount : ℕ → Number
  plus : Number → Number → Number
  minus : Number → Number → Number
  times : Number → Number → Number
  dividedBy : Number → Number → Number

variable {Number : Type} [LT Number] [DecidableLT Number]

/-- The Rust operations return what the operations of `arithmetic` return, and they never fail. -/
structure Computes (scalar : Scalar Number) (arithmetic : Arithmetic Number) : Prop where
  zero : scalar.zero = .ok arithmetic.zero
  infinity : scalar.infinity = .ok arithmetic.infinity
  from_count : ∀ count : Usize, scalar.from_count count = .ok (arithmetic.fromCount count.val)
  plus : ∀ first second, scalar.plus first second = .ok (arithmetic.plus first second)
  minus : ∀ first second, scalar.minus first second = .ok (arithmetic.minus first second)
  times : ∀ first second, scalar.times first second = .ok (arithmetic.times first second)
  divided_by : ∀ first second, scalar.divided_by first second = .ok (arithmetic.dividedBy first second)
  is_less : ∀ first second, scalar.is_less first second = .ok (decide (first < second))

variable (arithmetic : Arithmetic Number)

/-- The sum of the first `count` values. -/
def total (values : ℕ → Number) : ℕ → Number
  | 0 => arithmetic.zero
  | count + 1 => arithmetic.plus (total values count) (values count)

/-- The mean of the first `count` values. -/
def mean (values : ℕ → Number) (count : ℕ) : Number :=
  arithmetic.dividedBy (total arithmetic values count) (arithmetic.fromCount count)

/-- The sum of the first `count` values around `center`. -/
def sums (values : ℕ → Number) (center : Number) : ℕ → Number
  | 0 => arithmetic.zero
  | count + 1 => arithmetic.plus (sums values center count) (arithmetic.minus (values count) center)

/-- The sum of the squares of the first `count` values around `center`. -/
def squares (values : ℕ → Number) (center : Number) : ℕ → Number
  | 0 => arithmetic.zero
  | count + 1 => arithmetic.plus (squares values center count)
      (arithmetic.times (arithmetic.minus (values count) center) (arithmetic.minus (values count) center))

/-- The Rust function `interval_cost`. -/
def intervalCost (sum square : ℕ → Number) (first last : ℕ) : Number :=
  let difference := arithmetic.minus (sum (last + 1)) (sum first)
  let cost := arithmetic.minus (arithmetic.minus (square (last + 1)) (square first))
    (arithmetic.dividedBy (arithmetic.times difference difference) (arithmetic.fromCount (last - first + 1)))
  if arithmetic.zero < cost then cost else arithmetic.zero

/-- The Rust function `matrix_entry`. The function `cost` holds the costs of the layer before. -/
def matrixEntry (sum square cost : ℕ → Number) (row column : ℕ) : Number :=
  if row < column then arithmetic.infinity
  else arithmetic.plus (cost column) (intervalCost arithmetic sum square column row)

/-- The cost of the first `position` values after a layer: the field `cost` of the boundary `position`. -/
def layerCost (sum square : ℕ → Number) (count : ℕ) : ℕ → ℕ → Number
  | 0, position => if position = 0 then arithmetic.infinity else intervalCost arithmetic sum square 0 (position - 1)
  | layer + 1, position =>
    if position ≤ layer + 1 then arithmetic.infinity
    else matrixEntry arithmetic sum square (layerCost sum square count layer) (position - 1)
      (smawk (matrixEntry arithmetic sum square (layerCost sum square count layer)) (indices layer count)
        (indices layer count) (fun _ => 0) (position - 1))

/-- The column that the layer `layer` chooses for the row `position - 1`. -/
def layerChoice (sum square : ℕ → Number) (count layer position : ℕ) : ℕ :=
  smawk (matrixEntry arithmetic sum square (layerCost arithmetic sum square count (layer - 1)))
    (indices (layer - 1) count) (indices (layer - 1) count) (fun _ => 0) (position - 1)

/-- A chosen column is a column of its layer, for each comparison of the numbers. -/
theorem layerChoice_mem (sum square : ℕ → Number) {count layer position : ℕ} (hlayer : 1 ≤ layer)
    (hposition : layer < position) (hcount : position ≤ count) :
    layer ≤ layerChoice arithmetic sum square count layer position ∧
      layerChoice arithmetic sum square count layer position < count := by
  have hrow : position - 1 ∈ indices (layer - 1) count := mem_indices.2 (by omega)
  have hmem := SmawkChoice.smawk_mem (entry := matrixEntry arithmetic sum square
    (layerCost arithmetic sum square count (layer - 1))) _ _ (fun _ => 0) (List.ne_nil_of_mem hrow) _ hrow
  have hbounds := mem_indices.1 hmem
  exact ⟨by unfold layerChoice; omega, hbounds.2⟩

end OptimalDiscretizerProofs.Kernels.Program
