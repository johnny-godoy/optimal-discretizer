"""What the package promises to an installer: its version, its type information and a small compiled module."""

import importlib.metadata
import tomllib
from pathlib import Path

import optimal_discretizer
from optimal_discretizer.domain import optimal_partition

ROOT = Path(__file__).resolve().parents[2]


def test_the_version_of_the_installed_metadata_is_the_version_of_the_project_file() -> None:
    project = tomllib.loads((ROOT / "pyproject.toml").read_text(encoding="utf-8"))["project"]
    installed = importlib.metadata.version("optimal-discretizer")
    assert optimal_discretizer.__version__ == project["version"] == installed


def test_the_package_ships_its_type_information() -> None:
    package = Path(optimal_discretizer.__file__).parent
    assert (package / "py.typed").is_file()
    assert (package / "domain" / "optimal_partition.pyi").is_file()


def test_the_module_name_of_maturin_is_the_path_of_the_compiled_module() -> None:
    maturin = tomllib.loads((ROOT / "pyproject.toml").read_text(encoding="utf-8"))["tool"]["maturin"]
    assert maturin["module-name"] == optimal_partition.__name__


def test_the_release_build_strips_the_symbols_of_the_compiled_module() -> None:
    # pydistcheck in the release workflow fails on a compiled object with debug symbols, which stops the release.
    cargo = tomllib.loads((ROOT / "Cargo.toml").read_text(encoding="utf-8"))
    assert cargo["profile"]["release"]["strip"] in {"symbols", True}
