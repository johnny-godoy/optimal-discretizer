import OptimalDiscretizerProofs.Kernels.Smawk

/-!
# What SMAWK computes for a comparison that is no order

The numbers of the package are `f64`, and a NaN is not in order with any number. Two facts about the model of SMAWK hold
for each comparison, so they hold for `f64` too:

* `smawk_mem`: each row gets one of the columns.
* `smawk_congr`: the result for a row does not depend on the content of the output array before the call.
-/

namespace OptimalDiscretizerProofs.Kernels.SmawkChoice

open OptimalDiscretizerProofs.KMeans1D.Smawk
open OptimalDiscretizerProofs.Kernels.Smawk (mem_popWhile foldl_reduceStep_ne_nil)

variable {Number : Type} [LT Number] [DecidableLT Number] {entry : ℕ → ℕ → Number}

theorem scan_mem (row stop : ℕ) : ∀ (kept : List ℕ) (best : ℕ), kept ≠ [] →
    (scan entry row stop best kept).1 ∈ best :: kept ∧ (scan entry row stop best kept).2 ≠ [] ∧
      (scan entry row stop best kept).2 ⊆ kept
  | [], _, hne => absurd rfl hne
  | [_], _, _ => by simp [scan]
  | first :: second :: rest, best, _ => by
    unfold scan
    split
    · simp
    · obtain ⟨hbest, hne, hsubset⟩ := scan_mem row stop (second :: rest) (argminStep entry row best second)
        (List.cons_ne_nil _ _)
      refine ⟨?_, hne, fun column hcolumn => List.mem_cons_of_mem _ (hsubset hcolumn)⟩
      rcases List.mem_cons.1 hbest with hbest | hbest
      · rw [hbest]
        unfold argminStep
        split <;> simp
      · exact List.mem_cons_of_mem _ (List.mem_cons_of_mem _ hbest)

theorem scan_head_mem (row stop : ℕ) {kept : List ℕ} (hne : kept ≠ []) :
    (scan entry row stop (kept.headD 0) kept).1 ∈ kept := by
  have hmem := (scan_mem (entry := entry) row stop kept (kept.headD 0) hne).1
  cases kept with
  | nil => exact absurd rfl hne
  | cons first rest => simpa using hmem

theorem interp_mem (odd : ℕ → ℕ) (lastColumn : ℕ) {columns : List ℕ} :
    ∀ (rows kept : List ℕ) (output : ℕ → ℕ), kept ≠ [] → kept ⊆ columns →
      (∀ row ∈ odds rows, output row ∈ columns) → ∀ row, (row ∈ rows ∨ output row ∈ columns) →
        interp entry odd lastColumn rows kept output row ∈ columns
  | [], _, _, _, _, _, _, hrow => by simpa [interp] using hrow
  | [single], kept, output, hne, hsubset, _, row, hrow => by
    unfold interp
    by_cases hsame : row = single
    · subst hsame
      rw [Function.update_self]
      exact hsubset (scan_head_mem row _ hne)
    · rw [Function.update_of_ne hsame]
      simpa [hsame] using hrow
  | first :: second :: rest, kept, output, hne, hsubset, hodd, row, hrow => by
    unfold interp
    have hscan := scan_mem (entry := entry) first (odd second) kept (kept.headD 0) hne
    have hfirst := hsubset (scan_head_mem (entry := entry) first (odd second) hne)
    have hupdate : ∀ other, output other ∈ columns →
        Function.update output first (scan entry first (odd second) (kept.headD 0) kept).1 other ∈ columns := by
      intro other hother
      by_cases hsame : other = first
      · subst hsame; rw [Function.update_self]; exact hfirst
      · rwa [Function.update_of_ne hsame]
    refine interp_mem odd lastColumn rest _ _ hscan.2.1 (fun column hcolumn => hsubset (hscan.2.2 hcolumn))
      (fun other hother => hupdate other (hodd other (by simp [odds, hother]))) row ?_
    rcases hrow with hrow | hrow
    · rcases List.mem_cons.1 hrow with hrow | hrow
      · right; rw [hrow, Function.update_self]; exact hfirst
      · rcases List.mem_cons.1 hrow with hrow | hrow
        · right; exact hupdate row (hodd row (by simp [odds, hrow]))
        · exact Or.inl hrow
    · exact Or.inr (hupdate row hrow)

theorem interp_congr (odd odd' : ℕ → ℕ) (lastColumn : ℕ) :
    ∀ (rows kept : List ℕ) (output output' : ℕ → ℕ), (∀ row ∈ odds rows, odd row = odd' row) →
      (∀ row ∈ odds rows, output row = output' row) → ∀ row, (row ∈ rows ∨ output row = output' row) →
        interp entry odd lastColumn rows kept output row = interp entry odd' lastColumn rows kept output' row
  | [], _, _, _, _, _, _, hrow => by simpa [interp] using hrow
  | [single], kept, output, output', _, _, row, hrow => by
    unfold interp
    by_cases hsame : row = single
    · subst hsame; rw [Function.update_self, Function.update_self]
    · rw [Function.update_of_ne hsame, Function.update_of_ne hsame]
      simpa [hsame] using hrow
  | first :: second :: rest, kept, output, output', hodd, houtput, row, hrow => by
    unfold interp
    rw [← hodd second (by simp [odds])]
    have hupdate : ∀ best other, output other = output' other →
        Function.update output first best other = Function.update output' first best other := by
      intro best other hother
      by_cases hsame : other = first
      · subst hsame; rw [Function.update_self, Function.update_self]
      · rwa [Function.update_of_ne hsame, Function.update_of_ne hsame]
    refine interp_congr odd odd' lastColumn rest _ _ _ (fun other hother => hodd other (by simp [odds, hother]))
      (fun other hother => hupdate _ other (houtput other (by simp [odds, hother]))) row ?_
    rcases hrow with hrow | hrow
    · rcases List.mem_cons.1 hrow with hrow | hrow
      · right; rw [hrow, Function.update_self, Function.update_self]
      · rcases List.mem_cons.1 hrow with hrow | hrow
        · right; exact hupdate _ row (houtput row (by simp [odds, hrow]))
        · exact Or.inl hrow
    · exact Or.inr (hupdate _ row hrow)

theorem foldl_reduceStep_subset {rows : List ℕ} : ∀ (columns stack : List ℕ),
    columns.foldl (reduceStep entry rows) stack ⊆ columns ++ stack
  | [], _ => by simp
  | first :: columns, stack => by
    intro column hcolumn
    rcases List.mem_append.1 (foldl_reduceStep_subset columns _ hcolumn) with hcolumn | hcolumn
    · simp [hcolumn]
    · unfold reduceStep at hcolumn
      split at hcolumn
      · rcases List.mem_cons.1 hcolumn with hcolumn | hcolumn
        · simp [hcolumn]
        · simp [mem_popWhile hcolumn]
      · simp [mem_popWhile hcolumn]

theorem reduce_subset (rows columns : List ℕ) : reduce entry rows columns ⊆ columns := by
  intro column hcolumn
  unfold reduce at hcolumn
  simpa using foldl_reduceStep_subset columns [] (List.mem_reverse.1 hcolumn)

theorem reduce_ne_nil {rows columns : List ℕ} (hrows : rows ≠ []) (hne : columns ≠ []) :
    reduce entry rows columns ≠ [] := by
  unfold reduce
  rw [ne_eq, List.reverse_eq_nil_iff]
  exact foldl_reduceStep_ne_nil hrows _ _ (Or.inl hne)

/-- Each row gets one of the columns. -/
theorem smawk_mem : ∀ (rows columns : List ℕ) (output : ℕ → ℕ), columns ≠ [] → ∀ row ∈ rows,
    smawk entry rows columns output row ∈ columns
  | [], _, _, _, _, hrow => absurd hrow List.not_mem_nil
  | first :: rest, columns, output, hne, row, hrow => by
    rw [smawk]
    have hkept := reduce_ne_nil (entry := entry) (List.cons_ne_nil first rest) hne
    have hsubset := reduce_subset (entry := entry) (first :: rest) columns
    exact interp_mem _ _ _ _ _ hkept hsubset
      (fun other hother => hsubset (smawk_mem (odds (first :: rest)) _ output hkept other hother)) row (Or.inl hrow)
termination_by rows => rows.length
decreasing_by exact odds_length_lt (List.cons_ne_nil first rest)

/-- The result for a row does not depend on the content of the output array before the call. -/
theorem smawk_congr : ∀ (rows columns : List ℕ) (output output' : ℕ → ℕ), ∀ row ∈ rows,
    smawk entry rows columns output row = smawk entry rows columns output' row
  | [], _, _, _, _, hrow => absurd hrow List.not_mem_nil
  | first :: rest, columns, output, output', row, hrow => by
    rw [smawk, smawk]
    have hodd := smawk_congr (odds (first :: rest)) (reduce entry (first :: rest) columns) output output'
    exact interp_congr _ _ _ _ _ _ _ hodd hodd row (Or.inl hrow)
termination_by rows => rows.length
decreasing_by exact odds_length_lt (List.cons_ne_nil first rest)

end OptimalDiscretizerProofs.Kernels.SmawkChoice
