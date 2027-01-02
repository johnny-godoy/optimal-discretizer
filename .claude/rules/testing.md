# Test suites

Each suite answers one question. Pick the suite by the question that the change must answer, and add the guard of a bug
fix to the suite where the bug shows (`bug-fixes.md`).

| Suite | Directory | Question | Guards |
| --- | --- | --- | --- |
| Unit | `tests/unit/optimal_discretizer/` | Does one module do its job? | The mirrored layout (`check_layout.py`), 100 % coverage, mutation testing. cibuildwheel also runs it on each wheel. |
| Tools | `tests/unit/scripts/`, `tests/unit/workflows/`, `tests/unit/benchmarks/` | Do the scripts, the workflows and the benchmarks do their jobs? | The tests themselves. |
| Contract | `tests/contract/` | Do two files that state one fact agree? | The tests read each side from its source. |
| API | `tests/api/` | Do the public names and signatures stay the same? | The snapshot `public_api.json`. |
| Docs | `README.md`, `docs/`, docstrings | Does each example run? | Sybil (`just test-docs`). |

`just test` runs all of them but the docs suite.

## Contract tests

- A contract test reads each side from its source of truth: `pyproject.toml`, a workflow, a crate, a Lean file, the
  compiled module. It never copies a side into the test, because the copy goes stale.
- Two files that must keep one value equal (a Python version, a path filter, a pin) get a test that reads both.
- A kernel that Python calls needs a row in `CALLED` of `test_kernel_translation.py`, so that a reviewer sees each new
  crossing of the boundary.

## API tests

- A change of a public name or signature changes `public_api.json`. Review the diff, then update the snapshot with
  `UPDATE_SNAPSHOTS=1 uv run pytest tests/api --no-cov`. Add a changelog fragment, and mark a break with `**BREAKING:**`
  (`changelog-and-versioning.md`).

## Check

- Prove each new guard: break the code that it guards, watch the test fail, and restore the code.
- A contract or API test does not replace a unit test. Mutation testing reads the unit tests only.
