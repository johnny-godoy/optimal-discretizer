"""Check the platforms of ``wheels.yml`` and the daily test of the wheels for macOS on arm64."""

import re
import tomllib
from pathlib import Path
from typing import Any

import pytest
import yaml
from scripts.fixed_command import run_fixed

ROOT = Path(__file__).resolve().parents[3]
WORKFLOWS = ROOT / ".github" / "workflows"
CIBUILDWHEEL = tomllib.loads((ROOT / "pyproject.toml").read_text(encoding="utf-8"))["tool"]["cibuildwheel"]


def _jobs(workflow: str) -> dict[str, Any]:
    jobs: dict[str, Any] = yaml.safe_load((WORKFLOWS / workflow).read_text(encoding="utf-8"))["jobs"]
    return jobs


def _commands(job: dict[str, Any]) -> str:
    commands: list[str] = [step.get("run", "") for step in job["steps"]]
    return "\n".join(commands)


def test_the_intel_macos_wheel_claims_the_lowest_macos_of_the_rust_compiler() -> None:
    # The wheel claimed macOS 10.9 and its module needed 10.12, so delocate rejected the wheel.
    command = ["rustc", "--print", "deployment-target", "--target", "x86_64-apple-darwin"]
    lowest = run_fixed(command, cwd=ROOT).stdout.strip()
    target = CIBUILDWHEEL["macos"]["environment"]["MACOSX_DEPLOYMENT_TARGET"]
    assert f"MACOSX_DEPLOYMENT_TARGET={target}" == lowest


@pytest.mark.parametrize("workflow", ["wheels.yml", "release.yml"])
def test_no_release_job_waits_for_an_arm64_macos_runner(workflow: str) -> None:
    # GitHub had no arm64 macOS runner, so it cancelled the job and no platform could get its release.
    jobs = _jobs(workflow).values()
    matrices = [job.get("strategy", {}).get("matrix", {}) for job in jobs]
    runners = [job["runs-on"] for job in jobs if "runs-on" in job]
    runners += [runner for matrix in matrices for runner in matrix.get("os", [])]
    runners += [entry["os"] for matrix in matrices for entry in matrix.get("include", [])]
    named = [runner for runner in runners if not runner.startswith("${{")]
    assert named
    assert [runner for runner in named if not re.fullmatch(r"ubuntu-.+|windows-.+|macos-\d+-intel", runner)] == []


def test_the_cross_built_wheels_are_checked_and_then_tested_on_an_arm64_runner() -> None:
    wheels = _jobs("wheels.yml")["wheels"]
    arm64 = [entry for entry in wheels["strategy"]["matrix"]["include"] if entry.get("arch") == "arm64"]
    assert [entry["platform"] for entry in arm64] == ["macos-arm64"]
    assert "lipo -archs" in _commands(wheels)
    daily = _jobs("macos-arm64-daily.yml")["test"]
    assert daily["runs-on"] == "macos-15"
    downloads = [step["with"]["name"] for step in daily["steps"] if "download-artifact" in step.get("uses", "")]
    assert downloads == ["wheels-macos-arm64"]


def test_the_daily_test_covers_each_python_of_the_wheels() -> None:
    built = [re.sub(r"cp3(\d+)(t?)-\*", r"3.\1\2", identifier) for identifier in CIBUILDWHEEL["build"]]
    assert _jobs("macos-arm64-daily.yml")["test"]["strategy"]["matrix"]["python"] == built
