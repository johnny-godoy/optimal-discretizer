import OptimalDiscretizerProofs.Kernels.OptimalStarts
import OptimalDiscretizerProofs.KMeans1D.Optimality

/-!
# The Rust function `optimal_starts` is optimal, and it does not fail on `f64`

* `optimal_starts_optimal`: with the real numbers and infinity, `optimal_starts` returns a partition of the sorted
  values into `k` intervals, and its cost. No clustering of the values into `k` clusters costs less.
* `optimal_starts_float_total`: with `f64`, `optimal_starts` does not fail for the sizes that `check_shapes` accepts.
-/

open Aeneas Aeneas.Std Result

namespace OptimalDiscretizerProofs.Kernels.Optimality

open Finset
open optimal_discretizer_kernels
open OptimalDiscretizerProofs.KMeans1D.Cost (cost codeCost prefixSum prefixSquares codeCost_eq_cost)
open OptimalDiscretizerProofs.KMeans1D.DynamicProgram (backtrack partCost IsPartition layer)
open OptimalDiscretizerProofs.KMeans1D.Model
open OptimalDiscretizerProofs.KMeans1D.Contiguity (clusterCost)
open OptimalDiscretizerProofs.KMeans1D.Optimality (codeStarts_le_clusterCost)
open OptimalDiscretizerProofs.KMeans1D.Smawk (smawk IsLeftmostMin smawk_isLeftmostMin)
open Program OptimalStarts
open Smawk (naturals returns_of_spec)

/-! ## The real numbers and infinity -/

/-- Exact arithmetic on the real numbers and infinity. The difference, the product and the quotient of an infinity do
not occur in the program, so their value here has no effect. -/
noncomputable def exact : Arithmetic (WithTop ℝ) where
  zero := 0
  infinity := ⊤
  fromCount count := ((count : ℝ) : WithTop ℝ)
  plus first second := first + second
  minus := WithTop.map₂ fun first second => first - second
  times := WithTop.map₂ fun first second => first * second
  dividedBy := WithTop.map₂ fun first second => first / second

/-- The trait `Scalar` of the Rust code for exact arithmetic. -/
noncomputable def exactScalar : Scalar (WithTop ℝ) where
  coremarkerCopyInst := { cloneInst := { clone := fun number => ok number } }
  zero := ok exact.zero
  infinity := ok exact.infinity
  from_count count := ok (exact.fromCount count.val)
  plus first second := ok (exact.plus first second)
  minus first second := ok (exact.minus first second)
  times first second := ok (exact.times first second)
  divided_by first second := ok (exact.dividedBy first second)
  is_less first second := ok (decide (first < second))

theorem exactScalar_computes : Computes exactScalar exact where
  zero := rfl
  infinity := rfl
  from_count _ := rfl
  plus _ _ := rfl
  minus _ _ := rfl
  times _ _ := rfl
  divided_by _ _ := rfl
  is_less _ _ := rfl

theorem exact_minus (first second : ℝ) : exact.minus first second = ((first - second : ℝ) : WithTop ℝ) := rfl
theorem exact_times (first second : ℝ) : exact.times first second = ((first * second : ℝ) : WithTop ℝ) := rfl
theorem exact_dividedBy (first second : ℝ) : exact.dividedBy first second = ((first / second : ℝ) : WithTop ℝ) := rfl
theorem exact_plus (first second : ℝ) : exact.plus first second = ((first + second : ℝ) : WithTop ℝ) := rfl

variable (x : ℕ → ℝ)

/-- The values of the input as numbers of the program. -/
def embed (position : ℕ) : WithTop ℝ := (x position : WithTop ℝ)

theorem total_exact : ∀ count, total exact (embed x) count = ((∑ t ∈ range count, x t : ℝ) : WithTop ℝ)
  | 0 => by simp [total, exact]
  | count + 1 => by rw [total, total_exact count, embed, exact_plus, sum_range_succ]

theorem sums_exact (center : ℝ) : ∀ count,
    sums exact (embed x) center count = (prefixSum x center count : WithTop ℝ)
  | 0 => by simp [sums, exact, prefixSum]
  | count + 1 => by
    rw [sums, sums_exact center count, embed, exact_minus, exact_plus, prefixSum, prefixSum, sum_range_succ]

theorem squares_exact (center : ℝ) : ∀ count,
    squares exact (embed x) center count = (prefixSquares x center count : WithTop ℝ)
  | 0 => by simp [squares, exact, prefixSquares]
  | count + 1 => by
    rw [squares, squares_exact center count, embed, exact_minus, exact_times, exact_plus, prefixSquares,
      prefixSquares, sum_range_succ, pow_two]

variable {sum square : ℕ → WithTop ℝ} {center : ℝ}

theorem intervalCost_exact (hsum : ∀ count, sum count = (prefixSum x center count : WithTop ℝ))
    (hsquare : ∀ count, square count = (prefixSquares x center count : WithTop ℝ)) {first last : ℕ}
    (horder : first ≤ last) : intervalCost exact sum square first last = (cost x first (last + 1) : WithTop ℝ) := by
  rw [← codeCost_eq_cost x center (by omega : first < last + 1)]
  unfold intervalCost codeCost
  have hcount : exact.fromCount (last - first + 1) = (((last + 1 - first : ℕ) : ℝ) : WithTop ℝ) := by
    rw [show last + 1 - first = last - first + 1 by omega]; rfl
  have hzero : exact.zero = ((0 : ℝ) : WithTop ℝ) := rfl
  simp only [hsum, hsquare, hcount, hzero, exact_minus, exact_times, exact_dividedBy, WithTop.coe_lt_coe, ← pow_two]
  split_ifs with hpositive
  · rw [max_eq_left hpositive.le]
  · rw [max_eq_right (not_lt.1 hpositive)]

/-- If the costs of the layer before are those of the dynamic program, SMAWK reads the matrix of the model. -/
theorem matrixEntry_exact (hsum : ∀ count, sum count = (prefixSum x center count : WithTop ℝ))
    (hsquare : ∀ count, square count = (prefixSquares x center count : WithTop ℝ)) {before : ℕ → WithTop ℝ}
    {m row column : ℕ} (hbefore : before column = layer (cost x) m column) :
    matrixEntry exact sum square before row column = layerMatrix x m row column := by
  unfold matrixEntry layerMatrix
  by_cases hright : row < column
  · rw [ite_eq_left hright, ite_eq_right (by omega)]; rfl
  · rw [ite_eq_right hright, ite_eq_left (by omega), intervalCost_exact x hsum hsquare (by omega), hbefore]; rfl

/-- SMAWK returns the column of the model for each matrix that agrees with the model on its rows and columns. -/
theorem smawk_eq_smawkChoice (hx : Monotone x) {matrix : ℕ → ℕ → WithTop ℝ} {n m row : ℕ}
    (hagree : ∀ i ∈ indices m n, ∀ j ∈ indices m n, matrix i j = layerMatrix x m i j) (hrow : row ∈ indices m n) :
    smawk matrix (indices m n) (indices m n) (fun _ => 0) row = smawkChoice x n m row := by
  have hne := List.ne_nil_of_mem hrow
  have hmodel := smawk_isLeftmostMin (layerMatrix x m) (indices m n) (indices m n) (fun _ => 0)
    (layerMatrix_totallyMonotone x hx m _ _) (indices_pairwise m n) (indices_pairwise m n) hne row hrow
  have hmatrix := smawk_isLeftmostMin matrix (indices m n) (indices m n) (fun _ => 0)
    (TotallyMonotone.congr (layerMatrix_totallyMonotone x hx m _ _) hagree) (indices_pairwise m n)
    (indices_pairwise m n) hne row hrow
  have hsame : IsLeftmostMin (layerMatrix x m) row (indices m n)
      (smawk matrix (indices m n) (indices m n) (fun _ => 0) row) := by
    refine ⟨hmatrix.1, fun d hd => ?_, fun d hd hless => ?_⟩
    · rw [← hagree row hrow d hd, ← hagree row hrow _ hmatrix.1]; exact hmatrix.2.1 d hd
    · rw [← hagree row hrow d hd, ← hagree row hrow _ hmatrix.1]; exact hmatrix.2.2 d hd hless
  exact hsame.unique hmodel

/-- The layers of the program are the layers of the dynamic program. -/
theorem layerCost_exact (hx : Monotone x) (hsum : ∀ count, sum count = (prefixSum x center count : WithTop ℝ))
    (hsquare : ∀ count, square count = (prefixSquares x center count : WithTop ℝ)) (n : ℕ) :
    ∀ m e, m < e → e ≤ n → layerCost exact sum square n m e = layer (cost x) m e
  | 0, e, he, _ => by
    rw [layerCost, ite_eq_right (by omega), intervalCost_exact x hsum hsquare (Nat.zero_le _), layer,
      ite_eq_left he, show e - 1 + 1 = e by omega]
  | m + 1, e, he, hen => by
    have hagree : ∀ i ∈ indices m n, ∀ j ∈ indices m n,
        matrixEntry exact sum square (layerCost exact sum square n m) i j = layerMatrix x m i j := by
      intro i _ j hj
      have hbounds := mem_indices.1 hj
      exact matrixEntry_exact x hsum hsquare (layerCost_exact hx hsum hsquare n m j (by omega) (by omega))
    have hrow : e - 1 ∈ indices m n := mem_indices.2 (by omega)
    have hspec := smawk_choice_spec x hx (n := n) (m := m) (i := e - 1) (by omega) (by omega)
    have hcolumn := Finset.mem_Ico.1 hspec.1
    rw [layerCost, ite_eq_right (by omega), smawk_eq_smawkChoice x hx hagree hrow,
      hagree _ hrow _ (mem_indices.2 (by omega)), hspec.2.2, show e - 1 + 1 = e by omega]

theorem layerChoice_exact (hx : Monotone x) (hsum : ∀ count, sum count = (prefixSum x center count : WithTop ℝ))
    (hsquare : ∀ count, square count = (prefixSquares x center count : WithTop ℝ)) {n m e : ℕ} (he : m + 1 < e)
    (hen : e ≤ n) : layerChoice exact sum square n (m + 1) e = codeChoice x n (m + 1) e := by
  have hrow : e - 1 ∈ indices m n := mem_indices.2 (by omega)
  have hmodel := (codeSmawk_eq x hx (n := n) (m := m) (i := e - 1) (by omega) (by omega)
    fun j hj hjn => codeLayer_eq_layer x hx n m j hj hjn).1
  unfold layerChoice codeChoice
  rw [Nat.add_sub_cancel, hmodel]
  refine smawk_eq_smawkChoice x hx (fun i _ j hj => ?_) hrow
  have hbounds := mem_indices.1 hj
  exact matrixEntry_exact x hsum hsquare (layerCost_exact x hx hsum hsquare n m j (by omega) (by omega))

theorem backtrack_congr {choice choice' : ℕ → ℕ → ℕ} {n : ℕ}
    (hsame : ∀ m e, m + 1 < e → e ≤ n → choice (m + 1) e = choice' (m + 1) e)
    (hmem : ∀ m e, m + 1 < e → e ≤ n → choice' (m + 1) e ∈ Finset.Ico (m + 1) e) :
    ∀ m e, m < e → e ≤ n → backtrack choice m e = backtrack choice' m e
  | 0, _, _, _ => rfl
  | m + 1, e, he, hen => by
    have hbounds := Finset.mem_Ico.1 (hmem m e he hen)
    rw [backtrack, backtrack, hsame m e he hen, backtrack_congr hsame hmem m _ (by omega) (by omega)]

/-- **The Rust function `optimal_starts` is optimal in exact arithmetic.** For `count` sorted values and
`1 ≤ interval_count ≤ count`, the starts are those of a partition of the values into `interval_count` non-empty
intervals, and the function returns its cost. No clustering of the values into `interval_count` clusters costs less,
also if its clusters are no intervals. The list `starts` has the last interval first, as in the model. -/
theorem optimal_starts_optimal (hx : Monotone x) {count interval_count : ℕ} {values : Slice (WithTop ℝ)}
    {choices starts : Slice Usize} (hvalues : values.val = (List.range count).map fun t => (x t : WithTop ℝ))
    (hstarts : starts.val.length = interval_count) (hchoices : choices.val.length = interval_count * count)
    (hpositive : 1 ≤ interval_count) (hinterval : interval_count ≤ count) (hmax : 4 * count ≤ Usize.max) :
    optimal_starts exactScalar values choices starts ⦃ total_cost _ result =>
      let intervals := (naturals result.val).reverse
      IsPartition intervals count ∧ intervals.length = interval_count ∧
      total_cost = (partCost (cost x) intervals count : WithTop ℝ) ∧
      ∀ (labels : Fin count → Fin interval_count) (centers : Fin interval_count → ℝ),
        partCost (cost x) intervals count ≤ clusterCost (fun t : Fin count => x t) labels centers ⦄ := by
  have hmean : Program.mean exact (embed x) count = (((∑ t ∈ range count, x t) / count : ℝ) : WithTop ℝ) := by
    rw [Program.mean, total_exact]; rfl
  apply WP.spec_mono (optimal_starts_spec exactScalar_computes (value := embed x) hvalues hstarts hchoices hpositive
    hinterval hmax)
  rintro ⟨total_cost, rest, result⟩ hresult
  simp only [WP.uncurry'_pair, hmean] at hresult ⊢
  obtain ⟨hcost, hwalk⟩ := hresult
  have hsum := sums_exact x ((∑ t ∈ range count, x t) / count)
  have hsquare := squares_exact x ((∑ t ∈ range count, x t) / count)
  have hcode : (naturals result.val).reverse = codeStarts x count interval_count := by
    rw [hwalk]
    exact backtrack_congr (fun m e he hen => layerChoice_exact x hx hsum hsquare he hen)
      (fun m e he hen => (codeChoice_spec x hx count m e he hen).1) _ _ (by omega) le_rfl
  obtain ⟨hpartition, hlength, hvalue, _⟩ := optimal_starts_isLeast x hx hpositive hinterval
  rw [hcode]
  refine ⟨hpartition, hlength, ?_, codeStarts_le_clusterCost x hx hpositive hinterval⟩
  rw [hcost, layerCost_exact x hx hsum hsquare count _ _ (by omega) le_rfl, ← hvalue,
    codeLayer_eq_layer x hx count _ _ (by omega) le_rfl]

/-! ## The numbers of the package: `f64` -/

/-- The arithmetic of `f64`, as Lean models it. -/
def float : Arithmetic Float where
  zero := Float.ofBits 0
  infinity := core.f64.F64.INFINITY
  fromCount count := IScalar.toFloat (UScalar.hcast .Isize (⟨BitVec.ofNat _ count⟩ : Usize))
  plus := Float.add
  minus := Float.sub
  times := Float.mul
  dividedBy := Float.div

theorem float_computes : Computes F64.Insts.Optimal_discretizer_kernelsScalar float where
  zero := rfl
  infinity := rfl
  from_count count := by
    have hsame : (⟨BitVec.ofNat _ count.val⟩ : Usize) = count := congrArg UScalar.mk (BitVec.eq_of_toNat_eq (by
        rw [BitVec.toNat_ofNat]; exact Nat.mod_eq_of_lt count.bv.isLt))
    have hnumber : float.fromCount count.val = IScalar.toFloat (UScalar.hcast .Isize count) := by
      change IScalar.toFloat (UScalar.hcast .Isize (⟨BitVec.ofNat _ count.val⟩ : Usize)) = _
      rw [hsame]
    change F64.Insts.Optimal_discretizer_kernelsScalar.from_count count = _
    unfold F64.Insts.Optimal_discretizer_kernelsScalar.from_count
    rw [hnumber]
    simp [lift]
  plus _ _ := rfl
  minus _ _ := rfl
  times _ _ := rfl
  divided_by _ _ := rfl
  is_less _ _ := rfl

/-- **The Rust function `optimal_starts` does not fail on `f64`.** For the sizes that `check_shapes` accepts, no index
is out of bounds and no index arithmetic overflows, for each content of `values`, also for an infinity or a NaN. -/
theorem optimal_starts_float_total (values : Slice Float) (choices starts : Slice Usize)
    (hpositive : 1 ≤ starts.val.length) (hinterval : starts.val.length ≤ values.val.length)
    (hchoices : choices.val.length = starts.val.length * values.val.length)
    (hmax : 4 * values.val.length ≤ Usize.max) :
    ∃ result, optimal_starts F64.Insts.Optimal_discretizer_kernelsScalar values choices starts = ok result := by
  obtain ⟨result, hresult, _⟩ := returns_of_spec (optimal_starts_spec float_computes (eq_table values.val 0) rfl
    hchoices hpositive hinterval hmax)
  exact ⟨result, hresult⟩

end OptimalDiscretizerProofs.Kernels.Optimality
