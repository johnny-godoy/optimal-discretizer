# Repeated ignores and the ignores of other tools

`prek-and-ignores.md` says how to write the reason of a workaround in Python and TOML. This file adds two rules: one
cause gets one fix, and a workaround of every other tool carries a reason too.

## Count before you add

A copied ignore hides its cause, and the copies grow with each feature. So search first, and fix a cause that repeats
once.

- Before you add a workaround, run `rg` for its rule, or `uv run python -m scripts.compile_ignores`, and look for the
  same rule with the same reason.
- If three or more sites share one cause, fix the cause: a shared helper, a shared import, a fixture, or one config
  entry with a `reason:` block that names the pattern. Do not add a third copy.
- `scripts/check_ignore_repeats.py` fails when one rule has more than 5 sites outside the shared homes. Fix the cause.
  Do not add a file to `SHARED_HOMES` to pass it, unless that file holds the shared fix of the cause.
- A workaround for one tool must not appease another tool with a trick, such as a call that exists only so that vulture
  sees a caller. Use the mechanism of the tool (`ignore_names`), because a chain of workarounds hides the first cause.

| Repeated ignore | Shared fix |
| --- | --- |
| `suspicious-subprocess-import`, `subprocess-without-shell-equals-true` in `scripts/` | `run_fixed` in `scripts/fixed_command.py`. |
| `banned-api` for `argparse` in `scripts/` | `cyclopts`, which is in the dev group. |
| A vulture report of a hook that Python or pytest calls by name | `ignore_names` of `[tool.vulture]` in `pyproject.toml`. |

`scripts/template_files.py` lists the files of the Copier template that the checks leave out, because their fix belongs
in the template. A file that this repository owns does not go there.

## The other tools

`scripts/check_tool_ignores.py` checks the comments and settings of the tools below, and `scripts/check_native_ignores.py`
checks Rust and Lean. A tool that can be silenced needs a row here and a marker in the script.

| Workaround | Where the reason goes |
| --- | --- |
| A comment: `zizmor: ignore`, `nosemgrep`, `trufflehog:ignore`, `trivy:ignore`, `shellcheck disable`, `jscpd:ignore-start`, `deptry: ignore`, `assume` of Verus | A ` -- <reason>` directly after the marker. |
| A rule of `.github/zizmor.yml`, an entry of an ignore file, an ignore key of import-linter or deptry, an `exclude` or `-shellcheck=` of `prek.toml` | A `# reason:` block directly above. |
| A Rust lint (`#[expect(...)]`, `#![expect(...)]`) | `reason = "..."` inside the attribute. Clippy rejects `#[allow]` and an `expect` with no reason. |
| `#[rustfmt::skip]` | A `// <reason>` comment on the line of the attribute. |
| A Lean linter (`set_option linter.<name> false in`), a raised limit, `@[nolint]` | A ` -- <reason>` comment on the same line, or a `-- reason:` block directly above it. |
| A lint at level `allow` in `Cargo.toml`, an `allow-` key of `clippy.toml`, a linter off in `lakefile.toml` | A `# reason:` block directly above the key or its group. |

Do not edit these checks to make a violation pass.
