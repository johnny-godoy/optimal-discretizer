"""The Python versions that the package claims are the versions that CI tests.

``requires-python`` and the classifiers of ``pyproject.toml`` tell an installer which versions work. The matrices of
the workflows decide which versions are tested. A claim that differs from a matrix promises a version that no run
tested, or hides a version that works, so each test reads both sides from their files.
"""

import re
import tomllib
from pathlib import Path
from typing import Any

import pytest
import yaml

ROOT = Path(__file__).resolve().parents[2]
PYPROJECT: dict[str, Any] = tomllib.loads((ROOT / "pyproject.toml").read_text(encoding="utf-8"))
CLASSIFIER = re.compile(r'"Programming Language :: Python :: (3\.\d+)"')
CLAIMED: list[str] = CLASSIFIER.findall((ROOT / "pyproject.toml").read_text(encoding="utf-8"))


def _matrix_versions(file_name: str, job: str) -> list[str]:
    workflow = yaml.safe_load((ROOT / ".github" / "workflows" / file_name).read_text(encoding="utf-8"))
    versions: list[str] = workflow["jobs"][job]["strategy"]["matrix"]["python"]
    return versions


def _minor(version: str) -> int:
    return int(version.split(".")[1])


def test_requires_python_starts_at_the_oldest_claimed_version() -> None:
    assert PYPROJECT["project"]["requires-python"] == f">={CLAIMED[0]}"


def test_the_claimed_versions_are_in_order_with_no_gap() -> None:
    minors = [_minor(version) for version in CLAIMED]
    assert minors == list(range(minors[0], minors[-1] + 1))


def test_the_development_version_is_a_claimed_version() -> None:
    assert (ROOT / ".python-version").read_text(encoding="utf-8").strip() in CLAIMED


@pytest.mark.parametrize(
    ("file_name", "job"),
    [("ci.yml", "test-matrix"), ("install-weekly.yml", "install")],
)
def test_the_matrix_tests_every_claimed_version(file_name: str, job: str) -> None:
    assert _matrix_versions(file_name, job) == CLAIMED


def test_the_wheels_are_tested_on_every_claimed_version() -> None:
    identifiers: list[str] = PYPROJECT["tool"]["cibuildwheel"]["build"]
    with_lock = [match[1] for identifier in identifiers if (match := re.fullmatch(r"cp3(\d+)-\*", identifier))]
    assert [f"3.{minor}" for minor in with_lock] == CLAIMED


def test_the_limited_api_of_the_module_is_the_one_of_the_oldest_claimed_version() -> None:
    binding = tomllib.loads((ROOT / "rust" / "binding" / "Cargo.toml").read_text(encoding="utf-8"))
    assert f"abi3-py{CLAIMED[0].replace('.', '')}" in binding["dependencies"]["pyo3"]["features"]


def test_the_weekly_run_tests_the_version_after_the_newest_claimed_one() -> None:
    (pre_release,) = _matrix_versions("python-versions-weekly.yml", "pre-release")
    assert _minor(pre_release) == _minor(CLAIMED[-1]) + 1


def test_the_readme_names_the_claimed_versions() -> None:
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    assert f"CPython {CLAIMED[0]} to {CLAIMED[-1]}" in readme
