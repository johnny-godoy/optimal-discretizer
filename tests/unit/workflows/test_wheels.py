"""Check the settings of the wheel builds."""

import tomllib
from pathlib import Path

from scripts.fixed_command import run_fixed

ROOT = Path(__file__).resolve().parents[3]
CIBUILDWHEEL = tomllib.loads((ROOT / "pyproject.toml").read_text(encoding="utf-8"))["tool"]["cibuildwheel"]


def test_the_intel_macos_wheel_claims_the_lowest_macos_of_the_rust_compiler() -> None:
    # The wheel claimed macOS 10.9 and its module needed 10.12, so delocate rejected the wheel.
    command = ["rustc", "--print", "deployment-target", "--target", "x86_64-apple-darwin"]
    lowest = run_fixed(command, cwd=ROOT).stdout.strip()
    target = CIBUILDWHEEL["macos"]["environment"]["MACOSX_DEPLOYMENT_TARGET"]
    assert f"MACOSX_DEPLOYMENT_TARGET={target}" == lowest
