"""The names that ``optimal_discretizer`` exports, and the signature of each, against a snapshot.

A change of the public API changes ``public_api.json``, so the reviewer sees it in the diff of that file. Update the
snapshot with ``UPDATE_SNAPSHOTS=1 uv run pytest tests/api --no-cov``, and read the diff. An alias of an old name there
is a finding (``.claude/rules/renames.md``).
"""

import inspect
import os
import re
from collections.abc import Callable, Mapping
from pathlib import Path
from typing import Any

import attrs
import orjson
import pytest

import optimal_discretizer

SNAPSHOT = Path(__file__).parent / "public_api.json"
# The text of a default value that is an object holds its address, which changes in each process. Windows writes it in
# upper case.
_ADDRESS = re.compile(r" at 0x[0-9a-fA-F]+")
FUNCTIONS = [name for name in optimal_discretizer.__all__ if inspect.isfunction(getattr(optimal_discretizer, name))]


def _signature(target: Callable[..., object]) -> str | None:
    try:
        return _ADDRESS.sub("", str(inspect.signature(target)))
    except ValueError:
        return None  # an exception class of Python has no signature


def _members(target: type) -> list[str]:
    """List the public methods and properties of a class that the package defines. The attrs fields are left out.

    Returns
    -------
    list[str]
        The name of each member, with the signature of a method.

    """
    fields = {field.name for field in attrs.fields(target)} if attrs.has(target) else set()
    own = {
        name: member
        for base in reversed(target.__mro__)
        if base.__module__.startswith("optimal_discretizer")
        for name, member in vars(base).items()
        if not name.startswith("_") and name not in fields
    }
    return [f"{name}{_signature(member) if inspect.isfunction(member) else ''}" for name, member in sorted(own.items())]


def describe(target: object) -> dict[str, Any]:
    """Describe the facts of a public name that a user of the name depends on.

    Returns
    -------
    dict[str, Any]
        The kind, for a class its bases, fields and members, for a callable its signature, and for a mapping its keys.

    """
    if inspect.isclass(target):
        fields = attrs.fields(target) if attrs.has(target) else ()
        return {
            "kind": "class",
            "bases": [base.__name__ for base in target.__mro__[1:-1]],
            "fields": [f"{field.name}: {field.type}" for field in fields if not field.name.startswith("_")],
            "members": _members(target),
            "signature": _signature(target),
        }
    if callable(target):
        return {"kind": "function", "signature": _signature(target)}
    if isinstance(target, Mapping):
        return {"kind": "mapping", "keys": sorted(target)}
    return {"kind": type(target).__name__}


def test_the_public_surface_matches_the_snapshot() -> None:
    current = {name: describe(getattr(optimal_discretizer, name)) for name in optimal_discretizer.__all__}
    if os.environ.get("UPDATE_SNAPSHOTS"):
        SNAPSHOT.write_bytes(orjson.dumps(current, option=orjson.OPT_INDENT_2 | orjson.OPT_SORT_KEYS) + b"\n")
    expected = orjson.loads(SNAPSHOT.read_bytes())
    assert sorted(current) == sorted(expected), "an exported name was added or removed"
    changed = [name for name in current if current[name] != expected[name]]
    assert not changed, f"the API of {changed} changed: review it, then update the snapshot (see the module docstring)"


@pytest.mark.parametrize("address", ["0x7f3b5c0a", "0x0000020F6C1BAD40"])
def test_the_description_leaves_out_an_address_in_the_form_of_each_system(address: str) -> None:
    assert _ADDRESS.sub("", f"<function solve at {address}>") == "<function solve>"


def test_all_has_no_duplicate_and_no_private_name_but_the_version() -> None:
    names = optimal_discretizer.__all__
    assert len(set(names)) == len(names)
    assert [name for name in names if name.startswith("_")] == ["__version__"]


@pytest.mark.parametrize("name", optimal_discretizer.__all__)
def test_each_public_class_and_function_has_a_docstring_of_its_own(name: str) -> None:
    target = getattr(optimal_discretizer, name)
    if inspect.isclass(target) or inspect.isfunction(target):
        assert target.__doc__


@pytest.mark.parametrize("name", FUNCTIONS)
def test_each_public_function_documents_its_parameters_and_annotates_them(name: str) -> None:
    function = getattr(optimal_discretizer, name)
    signature = inspect.signature(function)
    hints = [signature.return_annotation, *(parameter.annotation for parameter in signature.parameters.values())]
    assert "Parameters\n" in (inspect.getdoc(function) or "")
    assert inspect.Signature.empty not in hints
