# Lean code

The proofs of `proofs/` are code, and a reader checks them line by line (`proofs.md`). The Lean code gets the bar of
the Python code: the style linters of Mathlib, no implicit names, a size limit, a line limit and a written reason for
each workaround. A warning fails CI, as a ruff finding does.

## The tools

| Tool | Config | What it checks | Where it runs |
| --- | --- | --- | --- |
| Mathlib linters | `leanOptions` of the library `OptimalDiscretizerProofs` in `proofs/lakefile.toml` | The standard set of Mathlib (`linter.mathlibStandardSet`): flexible `simp`, unused tactics and `simp` arguments, `show` that changes the goal, unused instances in a type, deprecated names. | Each `lake build`. |
| `autoImplicit = false` | `proofs/lakefile.toml` | Each variable has a binder. A typo does not become a new implicit argument. | Each `lake build`. |
| Warning check | `scripts/check_lean_warnings.py` | A warning or an error of a Lean file of this repository fails the job. | The job `lake build` of `proofs.yml`. |
| Axiom check | `scripts/check_lean_axioms.py` | No `sorry` and no new axiom (`proofs.md`). | The job `lake build` of `proofs.yml`. |
| Independent kernels | `scripts/check_lean_kernels.py` | Every proof passes in each kernel that Lean ships, and each main statement agrees with `proofs/statements.lock`. | The job `lake build` of `proofs.yml`. |
| Size check | `scripts/check_size.py` | A file of at most 800 lines, and a declaration of at most 100 lines from its keyword to its last line. | The `check-size` hook. |
| Line check | `scripts/check_line_length.py` | A line of at most 120 characters, as in the Python and the Rust code. | The `check-line-length` hook. |
| Ignore check | `scripts/check_native_ignores.py` | Each workaround has a reason, and no linter is turned off too often. | The `check-native-ignores` hook. |

Two linters of the Mathlib set are off, with the reason in `lakefile.toml`: the copyright header of Mathlib and its
line limit of 100 columns. The library `OptimalDiscretizerKernelsTranslation` holds the generated
`Kernels/Rust.lean` only, so the linters do not read a file that Aeneas writes. The files of `proofs/vendor/` belong
to another project and stay as they are.

## Write the proofs

- Close a goal with a `simp only [...]` list when other tactics follow it. A plain `simp` that does not close the goal
  is flexible: a new simp lemma of Mathlib changes the goal and breaks the next tactic. `simp?` writes the list.
- Use `change` to restate the goal, and `show` only to name the goal that you close.
- Take an instance (`[DecidableEq ι]`, `[Fintype ι]`) only if the statement needs it. If only the proof needs it, write
  `classical` in the proof, or `omit [...] in` before the theorem.
- Keep each declaration at 100 lines or fewer. Move a step with a name of its own into a lemma above it.
- Wrap a line at 120 characters. Indent a continuation line by four spaces, or by two more than the tactic block.

## Keep the claims true

- `#print axioms` can be fooled, so CI also replays each proof in the other kernels of Lean (`proofs/README.md`). Do not
  weaken that check, and do not remove its negative test `proofs/checks/KernelBypass.lean`: a check that accepts a false
  theorem shows nothing.
- `proofs/statements.lock` holds what the main theorems say. If it fails, a statement or a definition under it has
  another meaning. Name each changed line to the user, say what it means for the claim, and write the lock with
  `just proofs-kernels --update-lock` only after the user approves. A new theorem only adds lines, and needs no
  approval. The line `library` changes with the pin of Lean, Mathlib or Aeneas.
- A theorem with many hypotheses needs a witness: a theorem that applies it to one small input
  (`OptimalDiscretizerProofs/Kernels/Witnesses.lean`). Hypotheses that contradict each other make a theorem true and
  empty, and no kernel reports it.

## Silence a linter

- Fix the proof first. A linter of the Mathlib set marks a proof that breaks with the next Mathlib release.
- If a linter must stay off for one declaration, write `set_option linter.<name> false in` as the outermost line of the
  declaration, with a ` -- <reason>` comment on the same line.
- A raised limit (`maxHeartbeats`, `maxRecDepth`, `exponentiation.threshold`) follows the same form, and the reason
  says what needs the higher limit.
- An option of `lakefile.toml` that turns a linter off needs a `# reason:` block directly above it.

## Check

```bash
just proofs           # lake build, then the axiom check and the warning check
just proofs-kernels   # the independent kernels and the statement lock; needs bubblewrap
```

`prek run --all-files` runs the size, line and ignore checks. It does not run `lake build`, because the build takes
minutes. Run the build after each change of a Lean file.
