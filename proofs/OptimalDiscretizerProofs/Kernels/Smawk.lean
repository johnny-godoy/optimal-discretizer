import Mathlib
import OptimalDiscretizerProofs.KMeans1D.Smawk
import OptimalDiscretizerProofs.Kernels.Rust

/-!
# The Rust function `smawk` refines the Lean model of SMAWK

`optimal_discretizer_kernels.smawk` is the Aeneas translation of the Rust function `smawk` of `rust/kernels`. The
theorem `smawk_spec` says that the Rust function does not fail (no overflow, no index out of bounds), and that it
writes what `KMeans1D.Smawk.smawk` computes.

The theorem assumes nothing about the order of the numbers: `Reads` asks only that the operations return a value and
that `is_less` decides `<`. So it covers the real numbers, where SMAWK is correct, and `f64`, where a comparison with a
NaN is false.
-/

open Aeneas Aeneas.Std Result

namespace OptimalDiscretizerProofs.Kernels.Smawk

open optimal_discretizer_kernels
open OptimalDiscretizerProofs.KMeans1D.Smawk (rowAt popWhile reduceStep odds scan argminStep interp)

/-- The matrix of the Rust code has the entry `entry row column` in each row below `size` and each column from 1 to
`size - 1`, and `is_less` decides the order of the entries. -/
structure Reads {Number : Type} [LT Number] [DecidableLT Number] (scalar : Scalar Number)
    (boundaries : Slice (Boundary Number)) (entry : ℕ → ℕ → Number) (size : ℕ) : Prop where
  reads : ∀ row column : Usize, row.val < size → 1 ≤ column.val → column.val < size →
    matrix_entry scalar boundaries row column = ok (entry row.val column.val)
  less : ∀ first second : Number, scalar.is_less first second = ok (decide (first < second))

/-- A column that the matrix has: from 1 to `size - 1`. -/
def Column (size column : ℕ) : Prop := 1 ≤ column ∧ column < size

/-- The natural numbers of a list of machine integers. -/
def naturals (values : List Usize) : List ℕ := values.map (·.val)

/-- A slice of indices as the function that the model updates. It is 0 past the end. -/
def asFunction (values : Slice Usize) (index : ℕ) : ℕ := (values.val[index]!).val

/-- The rows at the positions `start, ..., count - 1`. -/
def rowsFrom (firstRow rowStep start count : ℕ) : List ℕ :=
  (List.range' start (count - start)).map fun position => firstRow + rowStep * position

/-- The first `count` kept columns as the stack of the model, top first. -/
def stackOf (kept : Slice Usize) (count : ℕ) : List ℕ := (naturals (kept.val.take count)).reverse

theorem rowsFrom_length (firstRow rowStep start count : ℕ) :
    (rowsFrom firstRow rowStep start count).length = count - start := by simp [rowsFrom]

theorem rowsFrom_cons {firstRow rowStep start count : ℕ} (hstart : start < count) :
    rowsFrom firstRow rowStep start count =
      (firstRow + rowStep * start) :: rowsFrom firstRow rowStep (start + 1) count := by
  unfold rowsFrom
  rw [show count - start = (count - (start + 1)) + 1 by omega, List.range'_succ, List.map_cons]

theorem rowsFrom_nil {firstRow rowStep start count : ℕ} (hstart : count ≤ start) :
    rowsFrom firstRow rowStep start count = [] := by
  simp [rowsFrom, Nat.sub_eq_zero_of_le hstart]

theorem rowAt_rowsFrom {firstRow rowStep count position : ℕ} (hposition : position < count) :
    rowAt (rowsFrom firstRow rowStep 0 count) position = firstRow + rowStep * position := by
  unfold rowAt rowsFrom
  rw [List.getD_eq_getElem _ _ (by simpa using hposition)]
  simp

/-- The rows at the odd positions are the rows of the recursive call. -/
theorem odds_rowsFrom (firstRow rowStep : ℕ) : ∀ count start : ℕ,
    odds (rowsFrom firstRow rowStep (2 * start) (2 * start + count)) =
      rowsFrom (firstRow + rowStep) (2 * rowStep) start (start + count / 2)
  | 0, start => by rw [rowsFrom_nil (by omega), rowsFrom_nil (by omega)]; rfl
  | 1, start => by rw [rowsFrom_cons (by omega), rowsFrom_nil (by omega), rowsFrom_nil (by omega)]; rfl
  | count + 2, start => by
    have hnext := odds_rowsFrom firstRow rowStep count (start + 1)
    rw [rowsFrom_cons (by omega), rowsFrom_cons (by omega), odds, rowsFrom_cons (start := start) (by omega)]
    rw [show 2 * (start + 1) = 2 * start + 1 + 1 by ring] at hnext
    rw [show 2 * start + (count + 2) = 2 * start + 1 + 1 + count by ring, hnext,
      show start + (count + 2) / 2 = start + 1 + count / 2 by omega]
    congr 1
    ring

theorem stackOf_length {kept : Slice Usize} {count : ℕ} (hcount : count ≤ kept.val.length) :
    (stackOf kept count).length = count := by simp [stackOf, naturals, hcount]

theorem stackOf_succ {kept : Slice Usize} {count : ℕ} (hcount : count < kept.val.length) :
    stackOf kept (count + 1) = (kept.val[count]).val :: stackOf kept count := by
  simp only [stackOf, naturals, List.take_succ_eq_append_getElem hcount, List.map_append, List.reverse_append,
    List.map_cons, List.map_nil, List.reverse_cons, List.reverse_nil, List.nil_append, List.cons_append]

theorem stackOf_set {kept : Slice Usize} {position : Usize} {column : Usize}
    (hposition : position.val < kept.val.length) :
    stackOf (kept.set position column) (position.val + 1) = column.val :: stackOf kept position.val := by
  rw [stackOf_succ (by simpa using hposition)]
  simp [stackOf, naturals, List.take_set_of_le]

theorem asFunction_set {values : Slice Usize} {index value : Usize} (hindex : index.val < values.val.length) :
    asFunction (values.set index value) = Function.update (asFunction values) index.val value.val := by
  funext other
  unfold asFunction
  by_cases hsame : other = index.val
  · subst hsame
    simp [hindex]
  · rw [Function.update_of_ne hsame]
    simp [List.getElem!_eq_getElem?_getD, List.getElem?_set_ne (Ne.symm hsame)]

variable {Number : Type} [LT Number] [DecidableLT Number] {scalar : Scalar Number}
  {boundaries : Slice (Boundary Number)} {entry : ℕ → ℕ → Number} {size : ℕ}

theorem matrix_entry_spec (hreads : Reads scalar boundaries entry size) {row column : Usize} (hrow : row.val < size)
    (hcolumn : Column size column.val) :
    matrix_entry scalar boundaries row column ⦃ result => result = entry row.val column.val ⦄ := by
  rw [hreads.reads _ _ hrow hcolumn.1 hcolumn.2]
  simp

theorem is_less_spec (hreads : Reads scalar boundaries entry size) (first second : Number) :
    scalar.is_less first second ⦃ result => result = decide (first < second) ⦄ := by
  rw [hreads.less]
  simp

/-! ## REDUCE -/

@[step]
theorem is_better_spec (hreads : Reads scalar boundaries entry size) {row column other : Usize} (hrow : row.val < size)
    (hcolumn : Column size column.val) (hother : Column size other.val) :
    is_better scalar boundaries row column other ⦃ result =>
      result = decide (entry row.val column.val < entry row.val other.val) ⦄ := by
  unfold is_better
  rw [hreads.reads _ _ hrow hcolumn.1 hcolumn.2, hreads.reads _ _ hrow hother.1 hother.2]
  simp [hreads.less]

theorem surviving_count_loop_spec (hreads : Reads scalar boundaries entry size) (first_row row_step : Usize)
    (kept : Slice Usize) (column count : Usize) (hmax : size ≤ Usize.max)
    (hrows : ∀ position < kept.val.length, first_row.val + row_step.val * position < size)
    (hcolumn : Column size column.val) (hcount : count.val ≤ kept.val.length)
    (hkept : ∀ other ∈ stackOf kept count.val, Column size other) :
    surviving_count_loop scalar boundaries first_row row_step kept column count ⦃ result =>
      result.val ≤ count.val ∧
      stackOf kept result.val = popWhile entry (rowsFrom first_row.val row_step.val 0 kept.val.length) column.val
        (stackOf kept count.val) ⦄ := by
  unfold surviving_count_loop
  split
  · step as ⟨previous, hprevious⟩
    have hsucc : count.val = previous.val + 1 := by scalar_tac
    have hinside : previous.val < kept.val.length := by omega
    have hrow := hrows previous.val hinside
    step as ⟨offset, hoffset⟩
    step as ⟨row, hrow_value⟩
    step as ⟨top, htop⟩
    have hstack := stackOf_succ hinside
    rw [← hsucc] at hstack
    have htop_value : (kept.val[previous.val]).val = top.val := by rw [htop]
    rw [htop_value] at hstack
    have hrow_eq : row.val = first_row.val + row_step.val * previous.val := by rw [hrow_value, hoffset]
    have htop_column : Column size top.val := hkept _ (by rw [hstack]; exact List.mem_cons_self)
    have hrow_inside : row.val < size := by omega
    step with is_better_spec hreads hrow_inside hcolumn htop_column as ⟨better, hbetter⟩
    have hlength : (stackOf kept previous.val).length = previous.val := stackOf_length hinside.le
    rw [hstack]
    simp only [popWhile, hlength, rowAt_rowsFrom hinside, ← hrow_eq]
    by_cases hless : entry row.val column.val < entry row.val top.val
    · simp only [hbetter, hless, decide_true, ite_true]
      apply WP.spec_mono (surviving_count_loop_spec hreads first_row row_step kept column previous hmax hrows hcolumn
        hinside.le fun other hother => hkept other (by rw [hstack]; exact List.mem_cons_of_mem _ hother))
      rintro result ⟨hresult, hpop⟩
      exact ⟨by omega, hpop⟩
    · simp [hbetter, hless, hstack]
  · have hzero : count.val = 0 := by scalar_tac
    simp [hzero, stackOf, naturals, popWhile]
termination_by count.val
decreasing_by omega

/-- Each column that REDUCE keeps comes from the stack before or is the new column. -/
theorem mem_popWhile {rows : List ℕ} {column other : ℕ} : ∀ {stack : List ℕ},
    other ∈ popWhile entry rows column stack → other ∈ stack
  | [], hother => by simp [popWhile] at hother
  | top :: stack, hother => by
    unfold popWhile at hother
    split at hother
    · exact List.mem_cons_of_mem _ (mem_popWhile hother)
    · exact hother

theorem reduceStep_column {rows stack : List ℕ} {column : ℕ} (hstack : ∀ other ∈ stack, Column size other)
    (hcolumn : Column size column) : ∀ other ∈ reduceStep entry rows stack column, Column size other := by
  intro other hother
  unfold reduceStep at hother
  split at hother
  · rcases List.mem_cons.1 hother with rfl | hother
    · exact hcolumn
    · exact hstack other (mem_popWhile hother)
  · exact hstack other (mem_popWhile hother)

theorem reduce_loop_spec (hreads : Reads scalar boundaries entry size) (first_row row_step : Usize)
    (columns kept : Slice Usize) (kept_count column_index : Usize) (hmax : size ≤ Usize.max)
    (hrows : ∀ position < kept.val.length, first_row.val + row_step.val * position < size)
    (hcolumns : ∀ column ∈ naturals columns.val, Column size column) (hcount : kept_count.val ≤ kept.val.length)
    (hkept : ∀ other ∈ stackOf kept kept_count.val, Column size other) :
    reduce_loop scalar boundaries first_row row_step columns kept kept_count column_index ⦃ count result =>
      result.val.length = kept.val.length ∧ count.val ≤ kept.val.length ∧
      stackOf result count.val = (naturals (columns.val.drop column_index.val)).foldl
        (reduceStep entry (rowsFrom first_row.val row_step.val 0 kept.val.length))
        (stackOf kept kept_count.val) ⦄ := by
  unfold reduce_loop
  simp only
  split
  · have hinside : column_index.val < columns.val.length := by scalar_tac
    step as ⟨column, hcolumn_value⟩
    have hcolumn : Column size column.val := hcolumns _ (by
      rw [hcolumn_value]; exact List.mem_map_of_mem (List.getElem_mem hinside))
    unfold surviving_count
    step with surviving_count_loop_spec hreads first_row row_step kept column kept_count hmax hrows hcolumn hcount
      hkept as ⟨survivors, hsurvivors, hpop⟩
    have hsurvivors_length : survivors.val ≤ kept.val.length := by omega
    have hpop_length := stackOf_length hsurvivors_length
    have hdrop : naturals (columns.val.drop column_index.val) =
        column.val :: naturals (columns.val.drop (column_index.val + 1)) := by
      rw [List.drop_eq_getElem_cons hinside, hcolumn_value]; rfl
    have hrows_length : (rowsFrom first_row.val row_step.val 0 kept.val.length).length = kept.val.length := by
      rw [rowsFrom_length]; omega
    have hnext := reduceStep_column (entry := entry)
      (rows := rowsFrom first_row.val row_step.val 0 kept.val.length) hkept hcolumn
    rw [hdrop, List.foldl_cons]
    by_cases hpush : survivors.val < kept.val.length
    · have hstep : reduceStep entry (rowsFrom first_row.val row_step.val 0 kept.val.length)
          (stackOf kept kept_count.val) column.val = column.val :: stackOf kept survivors.val := by
        unfold reduceStep
        rw [← hpop, hpop_length, hrows_length]
        simp [hpush]
      have hcondition : survivors < Slice.len kept := by scalar_tac
      simp only [hcondition, ite_true]
      step as ⟨pushed, hpushed⟩
      step as ⟨pushed_count, hpushed_count⟩
      step as ⟨next_index, hnext_index⟩
      have hstack : stackOf pushed pushed_count.val = column.val :: stackOf kept survivors.val := by
        rw [hpushed, hpushed_count]; exact stackOf_set hpush
      have hlength : pushed.val.length = kept.val.length := by rw [hpushed]; simp
      rw [hstep] at hnext ⊢
      apply WP.spec_mono (reduce_loop_spec hreads first_row row_step columns pushed pushed_count next_index hmax
        (by rw [hlength]; exact hrows) hcolumns (by omega) (by rw [hstack]; exact hnext))
      rintro ⟨count, result⟩ hresult
      simpa [hlength, hstack, hnext_index] using hresult
    · have hstep : reduceStep entry (rowsFrom first_row.val row_step.val 0 kept.val.length)
          (stackOf kept kept_count.val) column.val = stackOf kept survivors.val := by
        unfold reduceStep
        rw [← hpop, hpop_length, hrows_length]
        simp [hpush]
      have hcondition : ¬ survivors < Slice.len kept := by scalar_tac
      simp only [hcondition, ite_false]
      step as ⟨next_index, hnext_index⟩
      rw [hstep] at hnext ⊢
      apply WP.spec_mono (reduce_loop_spec hreads first_row row_step columns kept survivors next_index hmax hrows
        hcolumns hsurvivors_length hnext)
      rintro ⟨count, result⟩ hresult
      simpa [hnext_index] using hresult
  · have hend : columns.val.length ≤ column_index.val := by scalar_tac
    simp [List.drop_eq_nil_of_le hend, naturals, hcount]
termination_by columns.val.length - column_index.val
decreasing_by all_goals scalar_decr_tac

/-! ## INTERPOLATE -/

theorem scan_row_loop_spec (hreads : Reads scalar boundaries entry size) (row : Usize) (kept : Slice Usize)
    (stop_column position best_column : Usize) (hrow : row.val < size)
    (hkept : ∀ column ∈ naturals kept.val, Column size column) (hposition : position.val < kept.val.length) :
    scan_row_loop scalar boundaries row kept stop_column position best_column (entry row.val best_column.val)
      ⦃ best last => last.val < kept.val.length ∧
      (best.val, naturals (kept.val.drop last.val)) = scan entry row.val stop_column.val best_column.val
        (naturals (kept.val.drop position.val)) ⦄ := by
  unfold scan_row_loop
  have hlength := kept.property
  step as ⟨next, hnext⟩
  have hhead : naturals (kept.val.drop position.val) =
      (kept.val[position.val]).val :: naturals (kept.val.drop (position.val + 1)) := by
    rw [List.drop_eq_getElem_cons hposition]; rfl
  split
  · have hinside : position.val + 1 < kept.val.length := by scalar_tac
    have htail : naturals (kept.val.drop (position.val + 1)) =
        (kept.val[position.val + 1]).val :: naturals (kept.val.drop (position.val + 1 + 1)) := by
      rw [List.drop_eq_getElem_cons hinside]; rfl
    step as ⟨current, hcurrent⟩
    by_cases hstop : current = stop_column
    · subst hstop
      simp [hhead, htail, scan, hposition, hcurrent]
    · have hstop_value : (kept.val[position.val]).val ≠ stop_column.val := by
        intro hequal; apply hstop; rw [hcurrent]; scalar_tac
      simp only [bne_iff_ne, ne_eq, hstop, not_false_eq_true, ite_true]
      step as ⟨column, hcolumn_value⟩
      have hcolumn_next : (kept.val[position.val + 1]).val = column.val := by simp [hcolumn_value, hnext]
      have hcolumn : Column size column.val := hkept _ (by
        rw [← hcolumn_next]; exact List.mem_map_of_mem (List.getElem_mem hinside))
      step with matrix_entry_spec hreads hrow hcolumn as ⟨value, hvalue⟩
      step with is_less_spec hreads value (entry row.val best_column.val) as ⟨better, hbetter⟩
      rw [hhead, htail]
      simp only [scan, hstop_value, ite_false, argminStep, hcolumn_next]
      have hdecrease : kept.val.length - next.val < kept.val.length - position.val := by omega
      have hdrop : naturals (kept.val.drop next.val) =
          column.val :: naturals (kept.val.drop (position.val + 1 + 1)) := by rw [hnext, htail, hcolumn_next]
      by_cases hless : entry row.val column.val < entry row.val best_column.val
      · simp only [hbetter, hvalue, hless, decide_true, ite_true]
        rw [← hdrop]
        exact scan_row_loop_spec hreads row kept stop_column next column hrow hkept (by omega)
      · simp only [hbetter, hvalue, hless, decide_false, Bool.false_eq_true, ite_false]
        rw [← hdrop]
        exact scan_row_loop_spec hreads row kept stop_column next best_column hrow hkept (by omega)
  · have hlast : kept.val.length ≤ position.val + 1 := by scalar_tac
    rw [hhead, List.drop_eq_nil_of_le hlast]
    simp only [WP.spec_ok, naturals, List.map_nil, scan]
    refine ⟨hposition, ?_⟩
    rw [List.drop_eq_getElem_cons hposition, List.drop_eq_nil_of_le hlast]
    rfl
termination_by kept.val.length - position.val
decreasing_by all_goals assumption

theorem scan_row_spec (hreads : Reads scalar boundaries entry size) (row : Usize) (kept : Slice Usize)
    (start_position stop_column : Usize) (hrow : row.val < size)
    (hkept : ∀ column ∈ naturals kept.val, Column size column) (hposition : start_position.val < kept.val.length) :
    scan_row scalar boundaries row kept start_position stop_column ⦃ best last => last.val < kept.val.length ∧
      (best.val, naturals (kept.val.drop last.val)) = scan entry row.val stop_column.val
        ((naturals (kept.val.drop start_position.val)).headD 0) (naturals (kept.val.drop start_position.val)) ⦄ := by
  unfold scan_row
  step as ⟨first, hfirst⟩
  have hcolumn : Column size first.val := hkept _ (by
    rw [hfirst]; exact List.mem_map_of_mem (List.getElem_mem hposition))
  step with matrix_entry_spec hreads hrow hcolumn as ⟨value, hvalue⟩
  have hhead : (naturals (kept.val.drop start_position.val)).headD 0 = first.val := by
    rw [List.drop_eq_getElem_cons hposition, hfirst]; rfl
  rw [hhead, hvalue]
  exact scan_row_loop_spec hreads row kept stop_column start_position first hrow hkept hposition

/-- INTERPOLATE. The function `odd` holds the minima of the rows at the odd positions, which the recursion found. -/
theorem interpolate_loop_spec (hreads : Reads scalar boundaries entry size) (first_row row_step row_count : Usize)
    (kept argmin : Slice Usize) (position row_position : Usize) (odd : ℕ → ℕ) (hstep : 1 ≤ row_step.val)
    (hmax : 4 * size ≤ Usize.max)
    (hrows : ∀ index < row_count.val, first_row.val + row_step.val * index < size)
    (hkept : ∀ column ∈ naturals kept.val, Column size column) (hposition : position.val < kept.val.length)
    (hargmin : size ≤ argmin.val.length)
    (hodd : ∀ index, row_position.val ≤ 2 * index + 1 → 2 * index + 1 < row_count.val →
      asFunction argmin (first_row.val + row_step.val * (2 * index + 1)) =
        odd (first_row.val + row_step.val * (2 * index + 1)))
    (heven : ∃ index, row_position.val = 2 * index) :
    interpolate_loop scalar boundaries first_row row_step row_count kept argmin position row_position ⦃ result =>
      result.val.length = argmin.val.length ∧
      asFunction result = interp entry odd ((naturals kept.val).getLastD 0)
        (rowsFrom first_row.val row_step.val row_position.val row_count.val)
        (naturals (kept.val.drop position.val)) (asFunction argmin) ⦄ := by
  unfold interpolate_loop
  split
  · have hinside : row_position.val < row_count.val := by scalar_tac
    have hrow := hrows row_position.val hinside
    have hcount : row_count.val ≤ size := by
      have hlast := hrows (row_count.val - 1) (by omega)
      have hscale := Nat.le_mul_of_pos_left (row_count.val - 1) hstep
      omega
    step as ⟨offset, hoffset⟩
    step as ⟨row, hrow_value⟩
    step as ⟨next_position, hnext_position⟩
    have hrow_eq : row.val = first_row.val + row_step.val * row_position.val := by rw [hrow_value, hoffset]
    obtain ⟨half, hhalf⟩ := heven
    by_cases hlast : row_position.val + 1 < row_count.val
    · have hnext_row := hrows (row_position.val + 1) hlast
      have hexpand : row_step.val * (row_position.val + 1) = row_step.val * row_position.val + row_step.val := by ring
      have hcondition : next_position < row_count := by scalar_tac
      simp only [hcondition, ite_true]
      step as ⟨below, hbelow⟩
      step as ⟨stop, hstop⟩
      have hstop_value : stop.val = odd (first_row.val + row_step.val * (row_position.val + 1)) := by
        have hread := hodd half (by omega) (by omega)
        rw [← hhalf] at hread
        rw [← hread, hstop]
        unfold asFunction
        have hindex : below.val = first_row.val + row_step.val * (row_position.val + 1) := by omega
        simp only [← hindex]
        rw [getElem!_pos]
      step with scan_row_spec hreads row kept position stop (by omega) hkept hposition as
        ⟨best, last, hlast_inside, hscan⟩
      step as ⟨written, hwritten⟩
      step as ⟨following, hfollowing⟩
      have hdecrease : row_count.val - following.val < row_count.val - row_position.val := by omega
      have hfunction : asFunction written = Function.update (asFunction argmin) row.val best.val := by
        rw [hwritten]; exact asFunction_set (by omega)
      have hlength : written.val.length = argmin.val.length := by rw [hwritten]; simp
      apply WP.spec_mono (interpolate_loop_spec hreads first_row row_step row_count kept written last following odd
        hstep hmax hrows hkept hlast_inside (by omega) (by
          intro index hfrom hto
          rw [hfunction, Function.update_of_ne, hodd index (by omega) hto]
          rw [hrow_eq]
          intro hequal
          have := Nat.eq_of_mul_eq_mul_left hstep (Nat.add_left_cancel hequal)
          omega) ⟨half + 1, by omega⟩)
      rintro result ⟨hresult, hvalue⟩
      refine ⟨by omega, ?_⟩
      rw [hvalue, rowsFrom_cons hinside, rowsFrom_cons hlast, interp, hfunction, ← hrow_eq, ← hstop_value,
        ← hscan, hfollowing]
    · have hcondition : ¬ next_position < row_count := by scalar_tac
      simp only [hcondition, ite_false]
      step as ⟨last_index, hlast_index⟩
      step as ⟨stop, hstop⟩
      have hstop_value : (naturals kept.val).getLastD 0 = stop.val := by
        have hne : naturals kept.val ≠ [] := by
          intro hempty
          have := congrArg List.length hempty
          simp [naturals] at this
          simp [this] at hposition
        rw [List.getLastD_eq_getLast?, List.getLast?_eq_getLast_of_ne_nil hne, Option.getD_some,
          List.getLast_eq_getElem, hstop]
        simp [naturals, hlast_index]
      step with scan_row_spec hreads row kept position stop (by omega) hkept hposition as
        ⟨best, last, hlast_inside, hscan⟩
      step as ⟨written, hwritten⟩
      step as ⟨following, hfollowing⟩
      have hdecrease : row_count.val - following.val < row_count.val - row_position.val := by omega
      have hfunction : asFunction written = Function.update (asFunction argmin) row.val best.val := by
        rw [hwritten]; exact asFunction_set (by omega)
      have hlength : written.val.length = argmin.val.length := by rw [hwritten]; simp
      apply WP.spec_mono (interpolate_loop_spec hreads first_row row_step row_count kept written last following odd
        hstep hmax hrows hkept hlast_inside (by omega) (by intro index hfrom hto; omega) ⟨half + 1, by omega⟩)
      rintro result ⟨hresult, hvalue⟩
      refine ⟨by omega, ?_⟩
      rw [hvalue, rowsFrom_cons hinside, rowsFrom_nil (by omega), rowsFrom_nil (by omega), interp, interp, hfunction,
        ← hrow_eq, hstop_value, ← hscan]
  · have hend : row_count.val ≤ row_position.val := by scalar_tac
    simp [rowsFrom_nil hend, interp]
termination_by row_count.val - row_position.val
decreasing_by all_goals assumption

/-! ## SMAWK -/

theorem reduceStep_ne_nil {rows stack : List ℕ} {column : ℕ} (hrows : rows ≠ []) :
    reduceStep entry rows stack column ≠ [] := by
  unfold reduceStep
  split
  · simp
  · rename_i hfull
    intro hempty
    rw [hempty] at hfull
    exact hfull (List.length_pos_of_ne_nil hrows)

theorem foldl_reduceStep_ne_nil {rows : List ℕ} (hrows : rows ≠ []) : ∀ (columns stack : List ℕ),
    columns ≠ [] ∨ stack ≠ [] → columns.foldl (reduceStep entry rows) stack ≠ []
  | [], _, hstack => by simpa using hstack
  | _ :: columns, _, _ =>
    foldl_reduceStep_ne_nil hrows columns _ (Or.inr (reduceStep_ne_nil hrows))

theorem foldl_reduceStep_column {rows : List ℕ} : ∀ (columns stack : List ℕ),
    (∀ column ∈ columns, Column size column) → (∀ column ∈ stack, Column size column) →
      ∀ column ∈ columns.foldl (reduceStep entry rows) stack, Column size column
  | [], _, _, hstack => hstack
  | column :: columns, _, hcolumns, hstack =>
    foldl_reduceStep_column columns _ (fun other hother => hcolumns other (List.mem_cons_of_mem _ hother))
      (reduceStep_column hstack (hcolumns column List.mem_cons_self))

/-- **The Rust function `smawk` refines the model of SMAWK.** It does not fail if the rows are below `size`, the columns
are from 1 to `size - 1`, `argmin` has an entry for each row, and the index arithmetic fits (`4 * size`). The array
`argmin` then holds what `KMeans1D.Smawk.smawk` computes. -/
theorem smawk_spec (hreads : Reads scalar boundaries entry size) (first_row row_step row_count : Usize)
    (columns argmin : Slice Usize) (hmax : 4 * size ≤ Usize.max)
    (hstep : 0 < row_count.val → 1 ≤ row_step.val ∧ row_step.val ≤ 2 * size)
    (hrows : ∀ index < row_count.val, first_row.val + row_step.val * index < size)
    (hcolumns : ∀ column ∈ naturals columns.val, Column size column) (hne : columns.val ≠ [])
    (hargmin : size ≤ argmin.val.length) :
    smawk scalar boundaries first_row row_step row_count columns argmin ⦃ result =>
      result.val.length = argmin.val.length ∧
      asFunction result = KMeans1D.Smawk.smawk entry (rowsFrom first_row.val row_step.val 0 row_count.val)
        (naturals columns.val) (asFunction argmin) ⦄ := by
  unfold smawk
  split
  · have hpositive : 0 < row_count.val := by scalar_tac
    obtain ⟨hstep_positive, hstep_bound⟩ := hstep hpositive
    have hfirst := hrows 0 hpositive
    step as ⟨workspace, hworkspace⟩
    have hworkspace_length : workspace.val.length = row_count.val := by simp [hworkspace]
    simp only [lift, alloc.vec.Vec.deref_mut]
    unfold reduce
    step with reduce_loop_spec hreads first_row row_step columns workspace.slice 0#usize 0#usize (by omega)
      (by intro index hindex; exact hrows index (by rw [← hworkspace_length]; exact hindex)) hcolumns (by simp)
      (by simp [stackOf, naturals]) as ⟨kept_count, kept, hkept_length, hkept_count, hstack⟩
    have hworkspace_slice : workspace.slice.val.length = row_count.val := hworkspace_length
    rw [hworkspace_slice] at hkept_length hkept_count hstack
    have hfits : kept_count.val ≤ ({ slice := kept } : alloc.vec.Vec Usize).length := by
      change kept_count.val ≤ kept.val.length
      omega
    step with alloc.vec.Vec.index_RangeTo_spec { slice := kept } { «end» := kept_count } hfits
      as ⟨kept_columns, hkept_value, hkept_columns_length⟩
    have hkept_naturals : naturals kept_columns.val = KMeans1D.Smawk.reduce entry
        (rowsFrom first_row.val row_step.val 0 row_count.val) (naturals columns.val) := by
      have hreverse := congrArg List.reverse hstack
      simp only [stackOf, List.reverse_reverse] at hreverse
      simpa [hkept_value, KMeans1D.Smawk.reduce, List.slice, naturals, alloc.vec.Vec.val] using hreverse
    have hrows_ne : rowsFrom first_row.val row_step.val 0 row_count.val ≠ [] := by
      rw [rowsFrom_cons hpositive]; exact List.cons_ne_nil _ _
    have hkept_ne : naturals kept_columns.val ≠ [] := by
      rw [hkept_naturals]
      unfold KMeans1D.Smawk.reduce
      rw [ne_eq, List.reverse_eq_nil_iff]
      exact foldl_reduceStep_ne_nil hrows_ne _ _ (Or.inl (by simpa [naturals] using hne))
    have hkept_column : ∀ column ∈ naturals kept_columns.val, Column size column := by
      intro column hcolumn
      rw [hkept_naturals, KMeans1D.Smawk.reduce, List.mem_reverse] at hcolumn
      exact foldl_reduceStep_column _ _ hcolumns (by simp) column hcolumn
    have hkept_positive : 0 < kept_columns.val.length := by
      rw [List.length_pos_iff]; intro hempty; exact hkept_ne (by rw [hempty]; rfl)
    step as ⟨next_first, hnext_first⟩
    step as ⟨next_step, hnext_step⟩
    step as ⟨half, hhalf⟩
    have hdecrease : half.val < row_count.val := by omega
    have hstep_small : 1 < row_count.val → row_step.val < size := by
      intro hmany
      have := hrows 1 hmany
      omega
    step with smawk_spec hreads next_first next_step half kept_columns argmin hmax
      (by intro hhalf_positive; have := hstep_small (by omega); omega)
      (by
        intro index hindex
        have hrow := hrows (2 * index + 1) (by omega)
        rw [hnext_first, hnext_step]
        calc first_row.val + row_step.val + 2 * row_step.val * index
            = first_row.val + row_step.val * (2 * index + 1) := by ring
          _ < size := hrow)
      hkept_column (by intro hempty; rw [hempty] at hkept_positive; simp at hkept_positive) hargmin
      as ⟨odd_argmin, hodd_length, hodd_value⟩
    unfold interpolate
    apply WP.spec_mono (interpolate_loop_spec hreads first_row row_step row_count kept_columns odd_argmin 0#usize
      0#usize (asFunction odd_argmin) hstep_positive hmax hrows hkept_column (by simpa using hkept_positive)
      (by omega) (by intros; rfl) ⟨0, by simp⟩)
    rintro result ⟨hresult_length, hresult⟩
    refine ⟨by omega, ?_⟩
    have hodds := odds_rowsFrom first_row.val row_step.val row_count.val 0
    simp only [Nat.mul_zero, Nat.zero_add] at hodds
    rw [hnext_first, hnext_step, hhalf, ← hodds, hkept_naturals] at hodd_value
    rw [hresult]
    have hzero : (0#usize : Usize).val = 0 := rfl
    rw [hzero, List.drop_zero, hkept_naturals, hodd_value]
    conv_rhs => rw [rowsFrom_cons hpositive, KMeans1D.Smawk.smawk]
    rw [← rowsFrom_cons hpositive]
  · have hzero : row_count.val = 0 := by scalar_tac
    simp [hzero, rowsFrom, KMeans1D.Smawk.smawk]
termination_by row_count.val
decreasing_by all_goals omega

/-- **The Rust function `smawk` is correct.** In a linear order, if the matrix is totally monotone on increasing rows
and columns, the Rust function writes the leftmost column with the smallest entry of each row. -/
theorem smawk_leftmost {Value : Type} [LinearOrder Value] {scalar : Scalar Value} {boundaries : Slice (Boundary Value)}
    {entry : ℕ → ℕ → Value} (hreads : Reads scalar boundaries entry size) (first_row row_step row_count : Usize)
    (columns argmin : Slice Usize) (hmax : 4 * size ≤ Usize.max)
    (hstep : 1 ≤ row_step.val ∧ row_step.val ≤ 2 * size)
    (hrows : ∀ index < row_count.val, first_row.val + row_step.val * index < size)
    (hcolumns : ∀ column ∈ naturals columns.val, Column size column) (hne : columns.val ≠ [])
    (hargmin : size ≤ argmin.val.length) (hincreasing : (naturals columns.val).Pairwise (· < ·))
    (hmonotone : KMeans1D.Smawk.TotallyMonotone entry (rowsFrom first_row.val row_step.val 0 row_count.val)
      (naturals columns.val)) :
    smawk scalar boundaries first_row row_step row_count columns argmin ⦃ result =>
      ∀ row ∈ rowsFrom first_row.val row_step.val 0 row_count.val,
        KMeans1D.Smawk.IsLeftmostMin entry row (naturals columns.val) (asFunction result row) ⦄ := by
  apply WP.spec_mono (smawk_spec hreads first_row row_step row_count columns argmin hmax (fun _ => hstep) hrows
    hcolumns hne hargmin)
  rintro result ⟨_, hresult⟩ row hrow
  rw [hresult]
  refine KMeans1D.Smawk.smawk_isLeftmostMin entry _ _ _ hmonotone ?_ hincreasing (by simpa [naturals] using hne) row
    hrow
  unfold rowsFrom
  refine List.Pairwise.map _ (fun first second hless => ?_) List.pairwise_lt_range'
  exact Nat.add_lt_add_left (Nat.mul_lt_mul_of_pos_left hless hstep.1) _

/-! ## The numbers of the package: `f64` -/

/-- A program that meets a specification returns a value. -/
theorem returns_of_spec {Value : Type} {program : Result Value} {property : Value → Prop}
    (hspec : program ⦃ value => property value ⦄) : ∃ value, program = ok value ∧ property value := by
  cases program with
  | ret value => exact ⟨value, rfl, (WP.spec_ok value).1 hspec⟩
  | vis event rest => exact ((WP.spec_vis event rest).1 hspec).elim
  | div => exact (WP.spec_div.1 hspec).elim

/-- The scalar of the Rust code for `f64`. -/
abbrev float : Scalar Float := F64.Insts.Optimal_discretizer_kernelsScalar

/-- A choice between two numbers and then an addition return a value. -/
theorem choice_returns (condition : Bool) (before first second : Float) :
    (do
      let chosen ← if condition then ok first else ok second
      ok (before.add chosen)) ⦃ _ => True ⦄ := by
  cases condition <;> simp

/-- An entry of the matrix reads no boundary out of bounds when there is one more boundary than there are values. -/
theorem float_entry_total {boundaries : Slice (Boundary Float)} (hmax : size < Usize.max)
    (hboundaries : boundaries.val.length = size + 1) (row column : Usize) (hrow : row.val < size)
    (hcolumn : Column size column.val) : ∃ value, matrix_entry float boundaries row column = ok value := by
  have htotal : matrix_entry float boundaries row column ⦃ _ => True ⦄ := by
    obtain ⟨hfirst, hlast⟩ := hcolumn
    unfold matrix_entry
    split
    · simp [F64.Insts.Optimal_discretizer_kernelsScalar.infinity]
    · have hinside : column.val ≤ row.val := by scalar_tac
      unfold interval_cost
      step as ⟨start, _⟩
      step as ⟨difference, hdifference⟩
      step as ⟨count, hcount⟩
      simp only [F64.Insts.Optimal_discretizer_kernelsScalar.from_count]
      step as ⟨next, hnext⟩
      step as ⟨stop, _⟩
      simp only [F64.Insts.Optimal_discretizer_kernelsScalar.minus,
        F64.Insts.Optimal_discretizer_kernelsScalar.times, F64.Insts.Optimal_discretizer_kernelsScalar.divided_by,
        F64.Insts.Optimal_discretizer_kernelsScalar.zero, F64.Insts.Optimal_discretizer_kernelsScalar.is_less,
        F64.Insts.Optimal_discretizer_kernelsScalar.plus]
      step*
      exact choice_returns _ _ _ _
  obtain ⟨value, hvalue, _⟩ := returns_of_spec htotal
  exact ⟨value, hvalue⟩

/-- **The Rust function `smawk` does not fail on `f64`.** No index is out of bounds and no arithmetic overflows, for
every content of the boundaries, also for an infinity or a NaN. -/
theorem smawk_float_total {boundaries : Slice (Boundary Float)} (first_row row_step row_count : Usize)
    (columns argmin : Slice Usize) (hsize : 0 < size) (hmax : 4 * size ≤ Usize.max)
    (hboundaries : boundaries.val.length = size + 1) (hstep : 1 ≤ row_step.val ∧ row_step.val ≤ 2 * size)
    (hrows : ∀ index < row_count.val, first_row.val + row_step.val * index < size)
    (hcolumns : ∀ column ∈ naturals columns.val, Column size column) (hne : columns.val ≠ [])
    (hargmin : size ≤ argmin.val.length) :
    ∃ result, smawk float boundaries first_row row_step row_count columns argmin = ok result := by
  classical
  let entry : ℕ → ℕ → Float := fun row column =>
    if h : ∃ value, ∃ machineRow machineColumn : Usize, machineRow.val = row ∧ machineColumn.val = column ∧
      matrix_entry float boundaries machineRow machineColumn = ok value then h.choose else 0
  have hreads : Reads float boundaries entry size := by
    refine ⟨fun row column hrow hfirst hlast => ?_, fun first second => ?_⟩
    · obtain ⟨value, hvalue⟩ := float_entry_total (by omega) hboundaries row column hrow
        ⟨hfirst, hlast⟩
      have hexists : ∃ value, ∃ machineRow machineColumn : Usize, machineRow.val = row.val ∧
          machineColumn.val = column.val ∧ matrix_entry float boundaries machineRow machineColumn = ok value :=
        ⟨value, row, column, rfl, rfl, hvalue⟩
      have hentry : entry row.val column.val = hexists.choose := dite_eq_left hexists
      obtain ⟨machineRow, machineColumn, hsame_row, hsame_column, hchosen⟩ := hexists.choose_spec
      rw [hentry, ← hchosen, UScalar.eq_of_val_eq hsame_row, UScalar.eq_of_val_eq hsame_column]
    · simp [F64.Insts.Optimal_discretizer_kernelsScalar.is_less]
  obtain ⟨result, hresult, _⟩ := returns_of_spec (smawk_spec hreads first_row row_step row_count columns argmin
    hmax (fun _ => hstep) hrows hcolumns hne hargmin)
  exact ⟨result, hresult⟩

end OptimalDiscretizerProofs.Kernels.Smawk
