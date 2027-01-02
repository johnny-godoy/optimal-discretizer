# CLAUDE.md

<project>
optimal-discretizer: Exact 1-D k-means discretization for scikit-learn, with a Rust core.
The project comes from the Copier template modern-py. `copier update` brings the template changes, so change a
template file (a check script, a hook, a rule) in the template, not here, or the next update conflicts.
</project>

<commands>
Requirements: Python 3.14 or later for the tools (the package supports 3.12 to 3.15), `uv`, `just` and a Rust toolchain (`rustup`). The `justfile` is the one entry point: CI calls the
same recipes, so a local run fails exactly when CI fails.

```bash
just                 # list the recipes
just sync            # install the locked environment and the git hooks
just check           # every prek hook: ruff, vulture, deptry, pyrefly, import-linter, semgrep, the layout and ignore checks
just test            # the unit, contract and API tests; fails below 100% branch coverage
just test-docs       # the code examples of README.md, docs/ and the docstrings, with Sybil
just test-one tests/unit/optimal_discretizer/domain/test_summary.py::test_name   # one test, without the coverage gate
just clones          # fail on a copy-paste clone that origin/main lacks; needs Node.js
just mutate          # cosmic-ray on the lines that changed since origin/main; CI requires zero survivors
just docs            # build the docs as CI does: strict, and it fails on a docstring warning
just changelog       # add a changelog fragment
just proofs          # check the Lean proofs; needs elan, see .claude/rules/proofs.md
just proofs-kernels  # after `just proofs`: replay the proofs in independent kernels; needs bubblewrap, see .claude/rules/lean.md
just rust            # test the Rust crates and build their docs; `just verus` and `just translate` need the tools of rust/README.md
uv run python -m scripts.check_abstractions --search error base     # find a shared contract before you add one
```
</commands>

<layout>
`src/optimal_discretizer/` follows ports and adapters. A layer imports only the layers below it:
`adapters` (I/O and vendor SDKs), `domain` (pure logic) and `core`
(errors and types). Only `adapters` imports a vendor SDK. Read `.claude/rules/architecture.md` before you add a module.
import-linter, `scripts/check_layout.py` and the semgrep rules in `semgrep/` enforce the layout, and each fails
`just check`.

The kernel is Rust: `rust/kernels` holds the algorithm, `rust/guards` the check of its inputs, and `rust/binding` the
Python module `domain/optimal_partition`, which maturin builds. `uv sync` installs the package as an editable install and
compiles the kernel into `src/`. Run it again after a change of the Rust code. The kernel is outside the coverage and
mutation tools. `tests/unit/optimal_discretizer/domain/test_clustering.py` checks it against a plain dynamic program.

Aeneas translates `rust/kernels` to `proofs/OptimalDiscretizerProofs/Kernels/Rust.lean`, and the Lean proofs are about
that file. The translation records line numbers, so run `just translate` after each edit of `rust/kernels`, also a
comment. Change the kernel, the proofs and the paper together. Read `rust/README.md` before you change the kernel.
</layout>

<conventions>
Rules in `.claude/rules/` load automatically. Follow them, and keep these points in mind:

- Run `just check` and `just test` before you report a task as done. The hooks enforce the quality bar of the project.
- Use the libraries of `.claude/rules/libraries.md`. ruff and the layout check ban the alternatives, so a banned
  import fails at once.
- Return an attrs class, not a `dict` or a `tuple` of fields (`.claude/rules/types.md`). Semgrep enforces it.
- `beartype` checks the type hints of `optimal_discretizer` at run time, so write exact hints (`.claude/rules/types.md`).
- Search before you add a shared `Protocol`, `ABC` or cross-module helper, and register a new shared contract in
  `architecture/abstractions.yml` (`.claude/rules/reuse.md`), because a second contract for one job drifts from the first.
- The `python` code blocks of `README.md` and `docs/*.md` and the docstring `Examples` run as tests (`just test-docs`),
  so the site shows only code that works. Put setup that the reader does not need in an
  `<!-- invisible-code-block: python -->` comment.
- Give every variable, parameter and coefficient a descriptive name (`word_weight`, not `alpha`; `bin_index`, not
  `i`). See `.claude/rules/naming.md`.
- Ship each bug fix with a guard: a unit test or a semgrep rule that fails on the old code (`.claude/rules/bug-fixes.md`).
- Commit in small steps, each with one purpose and a conventional commit message (`type(scope): description`).
  Write the PR title the same way, and fill the PR template (`.claude/rules/commits-and-prs.md`). Hooks and CI check it.
- Add a changelog fragment (`just changelog`) for each user-visible change. Leave `CHANGELOG.md` and the version
  alone: the release workflow sets them after the merge (`.claude/rules/changelog-and-versioning.md`).
- Write a reason next to each `noqa`, `type: ignore`, pragma, skipped test and config ignore (` -- reason`, or a
  `# reason:` block in TOML). Fix the code or ask the user when a hook fails. Leave `scripts/check_ignores.py`,
  `scripts/ignore_sites.py` and the hook unchanged.
- Describe the code as it is now. Do not compare with an earlier version (`.claude/rules/writing-style.md`).
- Write documentation in ASD-STE100 style, and write prompts to Anthropic's prompting guide (`writing-style.md`).
- Ruff selects all rules with line length 120. Tests live in `tests/unit/optimal_discretizer/` and mirror `src/`.
  `tests/contract/` and `tests/api/` guard the facts that two files share and the public API (`.claude/rules/testing.md`).
- Hold the Rust and the Lean code to the bar of the Python code: each warning is an error, and the size limits, the
  120 columns and the reasons for workarounds apply. Read `.claude/rules/rust.md`, `.claude/rules/lean.md` or
  `.claude/rules/verification.md` before you change `rust/` or `proofs/`.
- Keep each unit small (`.claude/rules/size.md`), and rename a name everywhere in one change, with no alias
  (`.claude/rules/renames.md`).
- Before you add an ignore, count the ones with the same cause, and fix a cause that repeats
  (`.claude/rules/ignore-repeats.md`).
- Back each exact mathematical claim ("optimal", "minimal", "exact") with a Lean proof and a Typst paper in `proofs/`,
  and keep both true when the code changes (`.claude/rules/proofs.md`).
</conventions>
