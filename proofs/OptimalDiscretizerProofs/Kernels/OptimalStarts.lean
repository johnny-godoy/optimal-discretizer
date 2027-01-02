import OptimalDiscretizerProofs.Kernels.Program

/-!
# The Rust function `optimal_starts` computes the program

`optimal_starts_spec`: for sizes that `check_shapes` of `rust/guards` accepts, the translated Rust function
`optimal_starts` does not fail. It returns the cost of the last layer, and it writes the walk back through the chosen
columns. The theorem holds for each type of number whose operations return a value.
-/

open Aeneas Aeneas.Std Result

namespace OptimalDiscretizerProofs.Kernels.OptimalStarts

open optimal_discretizer_kernels
open OptimalDiscretizerProofs.KMeans1D.Model (indices mem_indices)
open OptimalDiscretizerProofs.KMeans1D.DynamicProgram (backtrack)
open Program
open Smawk (Reads Column naturals asFunction rowsFrom returns_of_spec)

/-! ## Arrays as functions -/

/-- The list `function 0, ..., function (count - 1)`. -/
def table {Value : Type} (function : ℕ → Value) (count : ℕ) : List Value := (List.range count).map function

theorem table_length {Value : Type} (function : ℕ → Value) (count : ℕ) : (table function count).length = count := by
  simp [table]

theorem table_getElem {Value : Type} (function : ℕ → Value) {count index : ℕ}
    (hindex : index < (table function count).length) : (table function count)[index] = function index := by
  simp [table]

theorem table_succ {Value : Type} (function : ℕ → Value) (count : ℕ) :
    table function (count + 1) = table function count ++ [function count] := by
  simp [table, List.range_succ]

theorem table_congr {Value : Type} {function function' : ℕ → Value} {count : ℕ}
    (hsame : ∀ index < count, function index = function' index) : table function count = table function' count :=
  List.map_congr_left fun index hindex => hsame index (List.mem_range.1 hindex)

theorem table_set {Value : Type} (function : ℕ → Value) (count index : ℕ) (value : Value) :
    (table function count).set index value = table (Function.update function index value) count := by
  apply List.ext_getElem (by simp [table])
  intro position _ _
  simp only [table, List.getElem_set, List.getElem_map, List.getElem_range, Function.update_apply, eq_comm]

/-- A list is the table of its entries. -/
theorem eq_table {Value : Type} (values : List Value) (default : Value) :
    values = table (fun index => values.getD index default) values.length := by
  apply List.ext_getElem (by simp [table])
  intro index hindex _
  simp [table, hindex]

theorem read_table {Value : Type} {values : Slice Value} {function : ℕ → Value} {count : ℕ} {index : Usize}
    (hvalues : values.val = table function count) (hindex : index.val < count) :
    Slice.index_usize values index ⦃ value => value = function index.val ⦄ := by
  have hlength : values.val.length = count := by rw [hvalues, table_length]
  have hinside : index.val < values.length := by simp only [Slice.length]; omega
  apply WP.spec_mono (Slice.index_usize_spec values index hinside)
  rintro value rfl
  simp only [hvalues, table_getElem]

variable {Number : Type} [LT Number] [DecidableLT Number] {scalar : Scalar Number} {arithmetic : Arithmetic Number}

/-- The boundary `position` of the Rust code. -/
def boundary (sum square cost : ℕ → Number) (position : ℕ) : Boundary Number :=
  ⟨sum position, square position, cost position⟩

/-! ## The entries of the matrix -/

theorem interval_cost_spec (hcomputes : Computes scalar arithmetic) {boundaries : Slice (Boundary Number)}
    {sum square cost : ℕ → Number} {count : ℕ} {first last : Usize}
    (hboundaries : boundaries.val = table (boundary sum square cost) (count + 1)) (hmax : 4 * count ≤ Usize.max)
    (horder : first.val ≤ last.val) (hlast : last.val < count) :
    interval_cost scalar boundaries first last ⦃ result =>
      result = intervalCost arithmetic sum square first.val last.val ⦄ := by
  unfold interval_cost
  step as ⟨difference, hdifference⟩
  step as ⟨length, hlength⟩
  rw [hcomputes.from_count]
  step as ⟨next, hnext⟩
  step with read_table hboundaries (index := next) (by omega) as ⟨stop, hstop⟩
  step with read_table hboundaries (index := first) (by omega) as ⟨start, hstart⟩
  simp only [hcomputes.minus, hcomputes.times, hcomputes.divided_by, hcomputes.zero, hcomputes.is_less]
  step with read_table hboundaries (index := next) (by omega) as ⟨stop', hstop'⟩
  step*
  all_goals
    rename_i hsign
    subst hstop hstart hstop'
    simp only [boundary, hlength, hdifference, hnext, decide_eq_true_eq] at hsign ⊢
    unfold intervalCost
    simp only [hsign, ite_true, ite_false]

theorem matrix_entry_spec (hcomputes : Computes scalar arithmetic) {boundaries : Slice (Boundary Number)}
    {sum square cost : ℕ → Number} {count : ℕ} {row column : Usize}
    (hboundaries : boundaries.val = table (boundary sum square cost) (count + 1)) (hmax : 4 * count ≤ Usize.max)
    (hrow : row.val < count) :
    matrix_entry scalar boundaries row column ⦃ result =>
      result = matrixEntry arithmetic sum square cost row.val column.val ⦄ := by
  unfold matrix_entry matrixEntry
  by_cases hright : row.val < column.val
  · have hcondition : column > row := by scalar_tac
    simp only [hcondition, hright, ite_true, hcomputes.infinity]
    simp
  · have hcondition : ¬ column > row := by scalar_tac
    simp only [hcondition, hright, ite_false]
    step with read_table hboundaries (index := column) (by omega) as ⟨start, hstart⟩
    step with interval_cost_spec hcomputes hboundaries hmax (first := column) (last := row) (by omega) hrow
      as ⟨interval, hinterval⟩
    rw [hcomputes.plus, hstart, hinterval]
    simp [boundary]

/-- SMAWK reads the matrix of the program. -/
theorem reads (hcomputes : Computes scalar arithmetic) {boundaries : Slice (Boundary Number)}
    {sum square cost : ℕ → Number} {count : ℕ}
    (hboundaries : boundaries.val = table (boundary sum square cost) (count + 1)) (hmax : 4 * count ≤ Usize.max) :
    Reads scalar boundaries (matrixEntry arithmetic sum square cost) count where
  reads row column hrow _ _ := by
    obtain ⟨value, hvalue, hresult⟩ := returns_of_spec
      (matrix_entry_spec hcomputes hboundaries hmax (column := column) hrow)
    rw [hvalue, hresult]
  less := hcomputes.is_less

/-! ## The mean and the boundaries -/

theorem mean_loop_spec (hcomputes : Computes scalar arithmetic) {values : Slice Number} {value : ℕ → Number}
    {count : ℕ} (hvalues : values.val = table value count) (index : Usize) (hindex : index.val ≤ count) :
    mean_loop scalar values (total arithmetic value index.val) index ⦃ result =>
      result = total arithmetic value count ⦄ := by
  have hlength : values.val.length = count := by rw [hvalues, table_length]
  unfold mean_loop
  simp only
  split
  · have hinside : index.val < count := by scalar_tac
    step with read_table hvalues hinside as ⟨current, hcurrent⟩
    rw [hcomputes.plus]
    step as ⟨next, hnext⟩
    have htotal : arithmetic.plus (total arithmetic value index.val) current = total arithmetic value next.val := by
      rw [hnext, hcurrent]; rfl
    rw [htotal]
    have hdecrease : count - next.val < count - index.val := by omega
    exact mean_loop_spec hcomputes hvalues next (by omega)
  · have hend : index.val = count := by scalar_tac
    simp [hend]
termination_by count - index.val
decreasing_by assumption

theorem mean_spec (hcomputes : Computes scalar arithmetic) {values : Slice Number} {value : ℕ → Number}
    {count : ℕ} (hvalues : values.val = table value count) :
    optimal_discretizer_kernels.mean scalar values ⦃ result => result = Program.mean arithmetic value count ⦄ := by
  have hlength : values.len.val = count := by
    have := table_length value count
    rw [← hvalues] at this
    scalar_tac
  unfold optimal_discretizer_kernels.mean
  simp only [hcomputes.zero, hcomputes.from_count, hcomputes.divided_by]
  rw [show arithmetic.zero = total arithmetic value (0#usize : Usize).val from rfl]
  step with mean_loop_spec hcomputes hvalues 0#usize (by simp) as ⟨sum, hsum⟩
  simp [hsum, hlength, Program.mean]

theorem value_boundaries_loop_spec (hcomputes : Computes scalar arithmetic) {values : Slice Number}
    {value : ℕ → Number} {count : ℕ} (hvalues : values.val = table value count) (center : Number)
    (hmax : 4 * count ≤ Usize.max) (boundaries : alloc.vec.Vec (Boundary Number)) (index : Usize)
    (hindex : index.val ≤ count)
    (hboundaries : boundaries.val = table (boundary (sums arithmetic value center) (squares arithmetic value center)
      fun _ => arithmetic.infinity) (index.val + 1)) :
    value_boundaries_loop scalar arithmetic.infinity values center boundaries (sums arithmetic value center index.val)
      (squares arithmetic value center index.val) index ⦃ result =>
      result.val = table (boundary (sums arithmetic value center) (squares arithmetic value center)
        fun _ => arithmetic.infinity) (count + 1) ⦄ := by
  have hlength : values.val.length = count := by rw [hvalues, table_length]
  unfold value_boundaries_loop
  simp only
  split
  · have hinside : index.val < count := by scalar_tac
    step with read_table hvalues hinside as ⟨current, hcurrent⟩
    simp only [hcomputes.minus, hcomputes.plus, hcomputes.times]
    have hroom : boundaries.val.length < Usize.max := by rw [hboundaries, table_length]; scalar_tac
    step as ⟨extended, hextended⟩
    step as ⟨next, hnext⟩
    have hsum : arithmetic.plus (sums arithmetic value center index.val) (arithmetic.minus current center) =
        sums arithmetic value center next.val := by rw [hnext, hcurrent]; rfl
    have hsquare : arithmetic.plus (squares arithmetic value center index.val)
        (arithmetic.times (arithmetic.minus current center) (arithmetic.minus current center)) =
        squares arithmetic value center next.val := by rw [hnext, hcurrent]; rfl
    rw [hsum, hsquare]
    have hdecrease : count - next.val < count - index.val := by omega
    apply value_boundaries_loop_spec hcomputes hvalues center hmax extended next (by omega)
    rw [hextended, hboundaries, hsum, hsquare, hnext, table_succ _ (index.val + 1)]
    rfl
  · have hend : index.val = count := by scalar_tac
    simp [hboundaries, hend]
termination_by count - index.val
decreasing_by assumption

theorem value_boundaries_spec (hcomputes : Computes scalar arithmetic) {values : Slice Number}
    {value : ℕ → Number} {count : ℕ} (hvalues : values.val = table value count) (center : Number)
    (hmax : 4 * count ≤ Usize.max) (hcount : 1 ≤ count) :
    value_boundaries scalar values center ⦃ result =>
      result.val = table (boundary (sums arithmetic value center) (squares arithmetic value center)
        fun _ => arithmetic.infinity) (count + 1) ⦄ := by
  have hlength : values.len.val = count := by
    have := table_length value count
    rw [← hvalues] at this
    scalar_tac
  unfold value_boundaries
  step as ⟨size, hsize⟩
  simp only [hcomputes.zero, hcomputes.infinity]
  have hroom : (alloc.vec.Vec.with_capacity (Boundary Number) size).val.length < Usize.max := by
    simp only [alloc.vec.Vec.with_capacity, alloc.vec.Vec.from_val, List.length_nil]
    scalar_tac
  step as ⟨boundaries, hboundaries⟩
  apply value_boundaries_loop_spec hcomputes hvalues center hmax boundaries 0#usize (by simp)
  rw [hboundaries]
  simp [alloc.vec.Vec.with_capacity, table, boundary, sums, squares]

/-! ## The layers -/

theorem first_layer_loop_spec (hcomputes : Computes scalar arithmetic) {boundaries : Slice (Boundary Number)}
    {sum square cost : ℕ → Number} {count : Usize}
    (hboundaries : boundaries.val = table (boundary sum square cost) (count.val + 1))
    (hmax : 4 * count.val ≤ Usize.max) (costs : alloc.vec.Vec Number) (row : Usize) (hrow : row.val ≤ count.val)
    (hcosts : costs.val = table (intervalCost arithmetic sum square 0) row.val) :
    first_layer_loop scalar boundaries count costs row ⦃ result =>
      result.val = table (intervalCost arithmetic sum square 0) count.val ⦄ := by
  unfold first_layer_loop
  split
  · have hinside : row.val < count.val := by scalar_tac
    step with interval_cost_spec hcomputes hboundaries hmax (first := 0#usize) (last := row) (by simp) hinside
      as ⟨interval, hinterval⟩
    have hroom : costs.val.length < Usize.max := by rw [hcosts, table_length]; scalar_tac
    step as ⟨extended, hextended⟩
    step as ⟨next, hnext⟩
    have hdecrease : count.val - next.val < count.val - row.val := by omega
    apply first_layer_loop_spec hcomputes hboundaries hmax extended next (by omega)
    rw [hextended, hcosts, hinterval, hnext, table_succ]
  · have hend : row.val = count.val := by scalar_tac
    simp [hcosts, hend]
termination_by count.val - row.val
decreasing_by assumption

omit [LT Number] [DecidableLT Number] in
theorem store_costs_loop_spec {sum square stored : ℕ → Number} {costs : Slice Number} {new : ℕ → Number} {count : ℕ}
    (hcosts : costs.val = table new count) (hmax : 4 * count ≤ Usize.max) (boundaries : Slice (Boundary Number))
    (row : Usize) (hrow : row.val ≤ count) (cost : ℕ → Number)
    (hboundaries : boundaries.val = table (boundary sum square cost) (count + 1))
    (hstored : ∀ position ≤ count,
      (if position ≤ row.val then cost position else new (position - 1)) = stored position) :
    store_costs_loop costs boundaries row ⦃ result =>
      result.val = table (boundary sum square stored) (count + 1) ⦄ := by
  have hlength : costs.val.length = count := by rw [hcosts, table_length]
  unfold store_costs_loop
  simp only
  split
  · have hinside : row.val < count := by scalar_tac
    step with read_table hcosts hinside as ⟨value, hvalue⟩
    step as ⟨next, hnext⟩
    have hbound : next.val < boundaries.length := by
      simp only [Slice.length]; rw [hboundaries, table_length]; omega
    step as ⟨old, write, hold, hwrite⟩
    have hold_value : old = boundary sum square cost next.val := by
      rw [hold]; simp only [hboundaries, table_getElem]
    have hdecrease : count - next.val < count - row.val := by omega
    apply store_costs_loop_spec hcosts hmax _ next (by omega) (Function.update cost next.val value)
    · rw [hwrite, Slice.set_val_eq, hboundaries, table_set]
      apply table_congr
      intro position _
      by_cases hsame : position = next.val
      · subst hsame; simp [boundary, hold_value]
      · simp [boundary, Function.update_of_ne hsame]
    · intro position hposition
      rw [← hstored position hposition]
      by_cases hsame : position = next.val
      · subst hsame
        rw [ite_eq_left le_rfl, Function.update_self, ite_eq_right (by omega), hvalue, hnext, Nat.add_sub_cancel]
      · rw [Function.update_of_ne hsame]
        by_cases hleft : position ≤ row.val
        · rw [ite_eq_left (by omega), ite_eq_left hleft]
        · rw [ite_eq_right (by omega), ite_eq_right hleft]
  · have hend : row.val = count := by scalar_tac
    simp only [WP.spec_ok]
    rw [hboundaries]
    apply table_congr
    intro position hposition
    have := hstored position (by omega)
    rw [ite_eq_left (by omega)] at this
    simp [boundary, this]
termination_by count - row.val
decreasing_by assumption

theorem column_range_loop_spec (first stop : Usize) (columns : alloc.vec.Vec Usize) (column : Usize)
    (horder : first.val ≤ column.val) (hstop : column.val ≤ stop.val)
    (hcolumns : naturals columns.val = List.range' first.val (column.val - first.val)) :
    column_range_loop stop columns column ⦃ result =>
      naturals result.val = List.range' first.val (stop.val - first.val) ⦄ := by
  unfold column_range_loop
  split
  · have hinside : column.val < stop.val := by scalar_tac
    have hroom : columns.val.length < Usize.max := by
      have := congrArg List.length hcolumns
      simp only [naturals, List.length_map, List.length_range'] at this
      scalar_tac
    step as ⟨extended, hextended⟩
    step as ⟨next, hnext⟩
    have hdecrease : stop.val - next.val < stop.val - column.val := by omega
    apply column_range_loop_spec first stop extended next (by omega) (by omega)
    rw [hextended, naturals, List.map_append, ← naturals, hcolumns, hnext,
      show column.val + 1 - first.val = (column.val - first.val) + 1 by omega, List.range'_concat]
    simp; omega
  · have hend : column.val = stop.val := by scalar_tac
    simp [hcolumns, hend]
termination_by stop.val - column.val
decreasing_by assumption

theorem read_index {values : Slice Usize} {index : Usize} (hindex : index.val < values.val.length) :
    Slice.index_usize values index ⦃ value => value.val = asFunction values index.val ⦄ := by
  apply WP.spec_mono (Slice.index_usize_spec values index hindex)
  rintro value rfl
  unfold asFunction
  rw [getElem!_pos values.val index.val hindex]

theorem next_layer_loop_spec (hcomputes : Computes scalar arithmetic) {boundaries : Slice (Boundary Number)}
    {sum square cost new : ℕ → Number} {layer count : Usize} {choices : Slice Usize}
    (hboundaries : boundaries.val = table (boundary sum square cost) (count.val + 1))
    (hmax : 4 * count.val ≤ Usize.max) (hlength : choices.val.length = count.val)
    (hnew : ∀ row < count.val, (if row < layer.val then arithmetic.infinity
      else matrixEntry arithmetic sum square cost row (asFunction choices row)) = new row)
    (costs : alloc.vec.Vec Number) (row : Usize) (hrow : row.val ≤ count.val)
    (hcosts : costs.val = table new row.val) :
    next_layer_loop scalar boundaries layer count choices costs row ⦃ result =>
      result.val = table new count.val ⦄ := by
  unfold next_layer_loop
  split
  · have hinside : row.val < count.val := by scalar_tac
    have hroom : costs.val.length < Usize.max := by rw [hcosts, table_length]; scalar_tac
    have hvalue := hnew row.val hinside
    have hpush : (if row < layer then do
          let value ← scalar.infinity
          alloc.vec.Vec.push costs value
        else do
          let column ← Slice.index_usize choices row
          let value ← matrix_entry scalar boundaries row column
          alloc.vec.Vec.push costs value) ⦃ extended => extended.val = table new (row.val + 1) ⦄ := by
      by_cases hleft : row.val < layer.val
      · have hcondition : row < layer := by scalar_tac
        simp only [hcondition, ite_true, hcomputes.infinity]
        rw [ite_eq_left hleft] at hvalue
        step as ⟨extended, hextended⟩
        rw [hextended, hcosts, hvalue, table_succ]
      · have hcondition : ¬ row < layer := by scalar_tac
        simp only [hcondition, ite_false]
        rw [ite_eq_right hleft] at hvalue
        step with read_index (values := choices) (index := row) (by omega) as ⟨column, hcolumn⟩
        step with matrix_entry_spec hcomputes hboundaries hmax (column := column) hinside as ⟨value, hentry⟩
        step as ⟨extended, hextended⟩
        rw [hextended, hcosts, hentry, hcolumn, hvalue, table_succ]
    step with hpush as ⟨extended, hextended⟩
    step as ⟨next, hnext⟩
    have hdecrease : count.val - next.val < count.val - row.val := by omega
    exact next_layer_loop_spec hcomputes hboundaries hmax hlength hnew extended next (by omega)
      (by rw [hextended, hnext])
  · have hend : row.val = count.val := by scalar_tac
    simp [hcosts, hend]
termination_by count.val - row.val
decreasing_by assumption

theorem rowsFrom_one (first count : ℕ) : rowsFrom first 1 0 count = List.range' first count := by
  unfold rowsFrom
  rw [List.range'_eq_map_range, List.range'_eq_map_range, List.map_map]
  apply List.map_congr_left
  intro position _
  simp

theorem next_layer_spec (hcomputes : Computes scalar arithmetic) {boundaries : Slice (Boundary Number)}
    {sum square : ℕ → Number} {before : ℕ} {layer count : Usize} {choices : Slice Usize}
    (hlayer : layer.val = before + 1) (hinside : layer.val < count.val)
    (hboundaries : boundaries.val = table (boundary sum square (layerCost arithmetic sum square count.val before))
      (count.val + 1))
    (hmax : 4 * count.val ≤ Usize.max) (hlength : choices.val.length = count.val) :
    next_layer scalar boundaries layer count choices ⦃ costs result =>
      costs.val = table (fun row => layerCost arithmetic sum square count.val (before + 1) (row + 1)) count.val ∧
      result.val.length = count.val ∧
      ∀ row, layer.val ≤ row → row < count.val →
        asFunction result row = layerChoice arithmetic sum square count.val layer.val (row + 1) ⦄ := by
  have hindices : indices before count.val = List.range' layer.val (count.val - layer.val) := by
    unfold indices; rw [hlayer]
  unfold next_layer column_range
  step as ⟨width, hwidth⟩
  step with column_range_loop_spec layer count (alloc.vec.Vec.with_capacity Usize width) layer le_rfl (by omega)
    (by simp [alloc.vec.Vec.with_capacity, naturals]) as ⟨columns, hcolumns⟩
  step as ⟨row_count, hrow_count⟩
  have hslice : naturals columns.deref.val = indices before count.val := by
    rw [hindices, ← hcolumns]
    simp [alloc.vec.Vec.deref, Slice.from_val]
  step with Smawk.smawk_spec (reads hcomputes hboundaries hmax) layer 1#usize row_count columns.deref choices hmax
    (by intro _; constructor <;> scalar_tac)
    (by
      intro index hindex
      have hone : (1#usize : Usize).val = 1 := rfl
      rw [hone]; omega)
    (by
      intro column hcolumn
      rw [hslice, mem_indices] at hcolumn
      exact ⟨by omega, hcolumn.2⟩)
    (by
      intro hempty
      have hfirst : layer.val ∈ indices before count.val := mem_indices.2 (by omega)
      rw [← hslice, hempty] at hfirst
      simp [naturals] at hfirst)
    (by omega) as ⟨chosen, hchosen_length, hchosen⟩
  rw [rowsFrom_one, hrow_count, ← hindices, hslice] at hchosen
  have hchoice : ∀ row, layer.val ≤ row → row < count.val →
      asFunction chosen row = layerChoice arithmetic sum square count.val layer.val (row + 1) := by
    intro row hfirst hlast
    rw [hchosen]
    unfold layerChoice
    rw [hlayer, Nat.add_sub_cancel, Nat.add_sub_cancel]
    exact SmawkChoice.smawk_congr _ _ _ _ _ (mem_indices.2 (by omega))
  step with next_layer_loop_spec hcomputes hboundaries hmax (layer := layer) (choices := chosen)
    (new := fun row => layerCost arithmetic sum square count.val (before + 1) (row + 1)) (by omega)
    (by
      intro row hrow
      unfold layerCost
      by_cases hleft : row < layer.val
      · rw [ite_eq_left hleft, ite_eq_left (by omega)]
      · rw [ite_eq_right hleft, ite_eq_right (by omega), hchoice row (by omega) hrow]
        unfold layerChoice
        rw [hlayer, Nat.add_sub_cancel, Nat.add_sub_cancel])
    (alloc.vec.Vec.with_capacity Number count) 0#usize (by simp) (by simp [alloc.vec.Vec.with_capacity, table])
    as ⟨costs, hcosts⟩
  exact ⟨hcosts, by omega, hchoice⟩

/-! ## The walk back -/

/-- The chosen columns of the layers `layer, ..., 1`, as the walk back reads them from the position `position`. -/
def walk (choice : ℕ → ℕ → ℕ) : ℕ → ℕ → List ℕ
  | 0, _ => []
  | layer + 1, position => choice (layer + 1) position :: walk choice layer (choice (layer + 1) position)

theorem backtrack_eq_walk (choice : ℕ → ℕ → ℕ) : ∀ layer position : ℕ,
    backtrack choice layer position = walk choice layer position ++ [0]
  | 0, _ => rfl
  | layer + 1, position => by rw [backtrack, walk, backtrack_eq_walk choice layer, List.cons_append]

theorem walk_back_loop_spec {choice : ℕ → ℕ → ℕ} {choices : Slice Usize} {count : Usize} {interval_count : ℕ}
    (hchoices : choices.val.length = interval_count * count.val)
    (hchoice : ∀ layer row, 1 ≤ layer → layer < interval_count → layer ≤ row → row < count.val →
      asFunction choices (layer * count.val + row) = choice layer (row + 1) ∧
        layer ≤ choice layer (row + 1) ∧ choice layer (row + 1) < count.val)
    (starts : Slice Usize) (last layer : Usize) (hstarts : starts.val.length = interval_count)
    (hlayer : layer.val < interval_count) (horder : layer.val ≤ last.val) (hlast : last.val < count.val) :
    walk_back_loop choices count starts last layer ⦃ result =>
      result.val.length = interval_count ∧
      naturals (result.val.drop 1) =
        (walk choice layer.val (last.val + 1)).reverse ++ naturals (starts.val.drop (layer.val + 1)) ⦄ := by
  unfold walk_back_loop
  split
  · have hpositive : 1 ≤ layer.val := by scalar_tac
    have hinside : layer.val * count.val + last.val < interval_count * count.val := by
      calc layer.val * count.val + last.val < (layer.val + 1) * count.val := by rw [Nat.add_mul]; omega
        _ ≤ interval_count * count.val := Nat.mul_le_mul_right _ hlayer
    have hfits := choices.property
    obtain ⟨hread, hlow, hhigh⟩ := hchoice layer.val last.val hpositive hlayer horder hlast
    step as ⟨offset, hoffset⟩
    step as ⟨position, hposition⟩
    step with read_index (values := choices) (index := position) (by omega) as ⟨first, hfirst⟩
    have hfirst_value : first.val = choice layer.val (last.val + 1) := by rw [hfirst, hposition, hoffset, hread]
    step as ⟨written, hwritten⟩
    step as ⟨next_last, hnext_last⟩
    step as ⟨next_layer, hnext_layer⟩
    have hdecrease : next_layer.val < layer.val := by omega
    have hwritten_length : written.val.length = interval_count := by rw [hwritten]; simpa using hstarts
    apply WP.spec_mono (walk_back_loop_spec hchoices hchoice written next_last next_layer hwritten_length (by omega)
      (by omega) (by omega))
    rintro result ⟨hresult_length, hresult⟩
    refine ⟨hresult_length, ?_⟩
    have hwalk : walk choice layer.val (last.val + 1) =
        first.val :: walk choice next_layer.val (next_last.val + 1) := by
      rw [show layer.val = next_layer.val + 1 by omega, walk, ← show layer.val = next_layer.val + 1 by omega,
        ← hfirst_value, show next_last.val + 1 = first.val by omega]
    have hdrop : naturals (written.val.drop (next_layer.val + 1)) =
        first.val :: naturals (starts.val.drop (layer.val + 1)) := by
      rw [show next_layer.val + 1 = layer.val by omega, List.drop_eq_getElem_cons (by omega)]
      simp [hwritten, naturals, List.drop_set_of_lt]
    rw [hresult, hwalk, hdrop]
    simp
  · have hzero : layer.val = 0 := by scalar_tac
    simp [hzero, walk, hstarts]
termination_by layer.val
decreasing_by assumption

theorem walk_back_spec {choice : ℕ → ℕ → ℕ} {choices : Slice Usize} {count : Usize} {interval_count : ℕ}
    (hchoices : choices.val.length = interval_count * count.val)
    (hchoice : ∀ layer row, 1 ≤ layer → layer < interval_count → layer ≤ row → row < count.val →
      asFunction choices (layer * count.val + row) = choice layer (row + 1) ∧
        layer ≤ choice layer (row + 1) ∧ choice layer (row + 1) < count.val)
    (starts : Slice Usize) (hstarts : starts.val.length = interval_count) (hpositive : 1 ≤ interval_count)
    (hcount : interval_count ≤ count.val) :
    walk_back choices count starts ⦃ result =>
      (naturals result.val).reverse = backtrack choice (interval_count - 1) count.val ⦄ := by
  unfold walk_back
  step as ⟨last, hlast⟩
  step as ⟨layer, hlayer⟩
  have hlayer_value : layer.val = interval_count - 1 := by scalar_tac
  step with walk_back_loop_spec hchoices hchoice starts last layer hstarts (by omega) (by omega) (by omega)
    as ⟨walked, hwalked_length, hwalked⟩
  step as ⟨result, hresult⟩
  have hhead : naturals result.val = 0 :: naturals (walked.val.drop 1) := by
    rw [hresult, Slice.set_val_eq]
    cases hvalues : walked.val with
    | nil => rw [hvalues] at hwalked_length; simp at hwalked_length; omega
    | cons head tail => simp [naturals]
  have hend : starts.val.drop (layer.val + 1) = [] := List.drop_eq_nil_of_le (by omega)
  rw [hhead, hwalked, hend, backtrack_eq_walk, hlayer_value, show last.val + 1 = count.val by omega]
  simp [naturals]

/-! ## All layers -/

omit [LT Number] [DecidableLT Number] in
theorem store_costs_spec {sum square stored cost new : ℕ → Number} {costs : Slice Number} {count : ℕ}
    (hcosts : costs.val = table new count) (hmax : 4 * count ≤ Usize.max) {boundaries : Slice (Boundary Number)}
    (hboundaries : boundaries.val = table (boundary sum square cost) (count + 1)) (hfirst : cost 0 = stored 0)
    (hstored : ∀ position < count, new position = stored (position + 1)) :
    store_costs scalar costs boundaries ⦃ result =>
      result.val = table (boundary sum square stored) (count + 1) ⦄ := by
  unfold store_costs
  apply store_costs_loop_spec hcosts hmax boundaries 0#usize (by simp) cost hboundaries
  intro position hposition
  have hzero : (0#usize : Usize).val = 0 := rfl
  rw [hzero]
  cases position with
  | zero => simpa using hfirst
  | succ position => simpa using hstored position (by omega)

/-- The block of each layer below `layer` holds the chosen columns of the layer. -/
def Chosen (choices : Slice Usize) (choice : ℕ → ℕ → ℕ) (count layer : ℕ) : Prop :=
  ∀ done row, 1 ≤ done → done < layer → done ≤ row → row < count →
    asFunction choices (done * count + row) = choice done (row + 1)

theorem optimal_starts_loop_spec (hcomputes : Computes scalar arithmetic) {sum square : ℕ → Number}
    {count interval_count : Usize} (hmax : 4 * count.val ≤ Usize.max) (hinterval : interval_count.val ≤ count.val)
    (choices : Slice Usize) (boundaries : alloc.vec.Vec (Boundary Number)) (layer : Usize)
    (hpositive : 1 ≤ layer.val) (hlayer : layer.val ≤ interval_count.val)
    (hlength : choices.val.length = interval_count.val * count.val)
    (hboundaries : boundaries.val =
      table (boundary sum square (layerCost arithmetic sum square count.val (layer.val - 1))) (count.val + 1))
    (hchosen : Chosen choices (layerChoice arithmetic sum square count.val) count.val layer.val) :
    optimal_starts_loop scalar choices count interval_count boundaries layer ⦃ result last =>
      result.val.length = interval_count.val * count.val ∧
      last.val = table (boundary sum square (layerCost arithmetic sum square count.val (interval_count.val - 1)))
        (count.val + 1) ∧
      Chosen result (layerChoice arithmetic sum square count.val) count.val interval_count.val ⦄ := by
  unfold optimal_starts_loop
  split
  · have hinside : layer.val < interval_count.val := by scalar_tac
    have hblock : (layer.val + 1) * count.val ≤ interval_count.val * count.val := Nat.mul_le_mul_right _ hinside
    rw [Nat.add_mul, Nat.one_mul] at hblock
    have hfits := choices.property
    step as ⟨block_start, hblock_start⟩
    step as ⟨block_end, hblock_end⟩
    have hderef : boundaries.deref.val = boundaries.val := by simp [alloc.vec.Vec.deref, Slice.from_val]
    step with core.slice.index.SliceIndexRangeUsizeSlice.index_mut.step_spec
      { start := block_start, «end» := block_end } choices (by scalar_tac)
      (by simp only [Slice.length]; omega) as ⟨block, write_block, hblock_value, hblock_length, hwrite_block⟩
    have hblock_count : block.val.length = count.val := by
      have : block.length = block_end.val - block_start.val := hblock_length
      simp only [Slice.length] at this
      omega
    step with next_layer_spec hcomputes (before := layer.val - 1) (layer := layer) (count := count)
      (choices := block) (by omega) (by omega) (by rw [hderef]; exact hboundaries) hmax hblock_count
      as ⟨costs, new_block, hcosts, hnew_length, hnew_block⟩
    simp only [lift, alloc.vec.Vec.deref_mut]
    have hcosts_deref : costs.deref.val = costs.val := by simp [alloc.vec.Vec.deref, Slice.from_val]
    step with store_costs_spec (scalar := scalar) (boundaries := boundaries.slice)
      (stored := layerCost arithmetic sum square count.val layer.val) (by rw [hcosts_deref]; exact hcosts) hmax
      hboundaries
      (by
        rw [show layer.val = (layer.val - 1) + 1 by omega]
        cases hbefore : layer.val - 1 <;> simp [layerCost])
      (by intro position _; rw [show layer.val - 1 + 1 = layer.val by omega])
      as ⟨stored, hstored⟩
    step as ⟨next, hnext⟩
    have hdecrease : interval_count.val - next.val < interval_count.val - layer.val := by omega
    have hwritten : write_block new_block = choices.setSlice! block_start.val new_block.val := hwrite_block new_block
    apply optimal_starts_loop_spec hcomputes hmax hinterval (write_block new_block) { slice := stored } next
      (by omega) (by omega)
    · rw [hwritten]
      have := Slice.setSlice!_length choices block_start.val new_block.val
      simp only [Slice.length] at this
      omega
    · rw [hnext, Nat.add_sub_cancel]; exact hstored
    · intro done row hdone hbelow hfirst hrow
      have hread : asFunction (write_block new_block) (done * count.val + row) =
          if done = layer.val then asFunction new_block row else asFunction choices (done * count.val + row) := by
        rw [hwritten]
        unfold asFunction
        by_cases hsame : done = layer.val
        · rw [ite_eq_left hsame, hsame]
          have hmiddle := Slice.setSlice!_getElem!_middle choices new_block.val block_start.val
            (layer.val * count.val + row) (by simp only [Slice.length]; omega)
          rw [Slice.getElem!_Nat_eq] at hmiddle
          rw [hmiddle, hblock_start, Nat.add_sub_cancel_left]
        · rw [ite_eq_right hsame]
          have hbefore : (done + 1) * count.val ≤ layer.val * count.val := Nat.mul_le_mul_right _ (by omega)
          rw [Nat.add_mul, Nat.one_mul] at hbefore
          have hprefix := Slice.setSlice!_getElem!_prefix choices new_block.val block_start.val
            (done * count.val + row) (by omega)
          rw [Slice.getElem!_Nat_eq, Slice.getElem!_Nat_eq] at hprefix
          rw [hprefix]
      rw [hread]
      by_cases hsame : done = layer.val
      · rw [ite_eq_left hsame, hsame]; exact hnew_block row (by omega) hrow
      · rw [ite_eq_right hsame]; exact hchosen done row hdone (by omega) hfirst hrow
  · have hend : layer.val = interval_count.val := by scalar_tac
    simp only [WP.spec_ok, WP.uncurry'_pair]
    exact ⟨hlength, hend ▸ hboundaries, hend ▸ hchosen⟩
termination_by interval_count.val - layer.val
decreasing_by assumption

/-- **The Rust function `optimal_starts` computes the program.** The sizes are those that `check_shapes` of
`rust/guards` accepts. The function does not fail, it returns the cost of the last layer, and it writes the walk back
through the chosen columns. -/
theorem optimal_starts_spec (hcomputes : Computes scalar arithmetic) {values : Slice Number} {value : ℕ → Number}
    {count interval_count : ℕ} {choices starts : Slice Usize} (hvalues : values.val = table value count)
    (hstarts : starts.val.length = interval_count) (hchoices : choices.val.length = interval_count * count)
    (hpositive : 1 ≤ interval_count) (hinterval : interval_count ≤ count) (hmax : 4 * count ≤ Usize.max) :
    optimal_starts scalar values choices starts ⦃ cost _ result =>
      let center := Program.mean arithmetic value count
      let sum := sums arithmetic value center
      let square := squares arithmetic value center
      cost = layerCost arithmetic sum square count (interval_count - 1) count ∧
      (naturals result.val).reverse =
        backtrack (layerChoice arithmetic sum square count) (interval_count - 1) count ⦄ := by
  have hcount : values.len.val = count := by
    have := table_length value count
    rw [← hvalues] at this
    scalar_tac
  have hlen : starts.len.val = interval_count := by scalar_tac
  unfold optimal_starts
  simp only
  step with mean_spec hcomputes hvalues as ⟨center, hcenter⟩
  subst hcenter
  step with value_boundaries_spec hcomputes hvalues (Program.mean arithmetic value count) hmax (by omega)
    as ⟨boundaries, hboundaries⟩
  obtain ⟨sum, hsum⟩ : ∃ sum, sum = sums arithmetic value (Program.mean arithmetic value count) := ⟨_, rfl⟩
  obtain ⟨square, hsquare⟩ : ∃ square, square = squares arithmetic value (Program.mean arithmetic value count) :=
    ⟨_, rfl⟩
  rw [← hsum, ← hsquare] at hboundaries ⊢
  have hderef : boundaries.deref.val = boundaries.val := by simp [alloc.vec.Vec.deref, Slice.from_val]
  unfold first_layer
  step with first_layer_loop_spec hcomputes (count := values.len) (by rw [hderef, hcount]; exact hboundaries)
    (by rw [hcount]; exact hmax) (alloc.vec.Vec.with_capacity Number values.len) 0#usize (by simp)
    (by simp [alloc.vec.Vec.with_capacity, table]) as ⟨costs, hcosts⟩
  rw [hcount] at hcosts
  have hcosts_deref : costs.deref.val = costs.val := by simp [alloc.vec.Vec.deref, Slice.from_val]
  simp only [lift, alloc.vec.Vec.deref_mut]
  step with store_costs_spec (scalar := scalar) (boundaries := boundaries.slice)
    (stored := layerCost arithmetic sum square count 0) (by rw [hcosts_deref]; exact hcosts) hmax hboundaries
    (by simp [layerCost]) (by intro position _; simp [layerCost]) as ⟨stored, hstored⟩
  step with optimal_starts_loop_spec hcomputes (sum := sum) (square := square) (count := values.len)
    (interval_count := starts.len) (by omega) (by omega) choices { slice := stored } 1#usize (by simp)
    (by rw [hlen]; simpa using hpositive) (by rw [hlen, hcount]; exact hchoices) (by rw [hcount]; exact hstored)
    (by intro done row hdone hbelow; simp at hbelow; omega)
    as ⟨chosen, last, hchosen_length, hlast, hchosen⟩
  rw [hcount, hlen] at hchosen_length hlast hchosen
  step with walk_back_spec (count := values.len) (interval_count := interval_count) (choices := chosen)
    (choice := layerChoice arithmetic sum square count) (by rw [hcount]; exact hchosen_length)
    (by
      intro layer row hlayer hbelow hfirst hrow
      rw [hcount] at hrow ⊢
      exact ⟨hchosen layer row hlayer hbelow hfirst hrow,
        layerChoice_mem arithmetic sum square hlayer (by omega) (by omega)⟩)
    starts hstarts hpositive (by omega) as ⟨result, hresult⟩
  rw [hcount] at hresult
  have hbound : values.len.val < last.val.length := by rw [hlast, table_length]; omega
  step as ⟨final, hfinal⟩
  refine ⟨?_, hresult⟩
  rw [hfinal]
  simp only [hlast, table_getElem, hcount, boundary]

end OptimalDiscretizerProofs.Kernels.OptimalStarts
