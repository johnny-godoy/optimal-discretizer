"""The kernel has the same name and the same parameters in Rust, in Lean, in the binding and in Python.

The crate ``rust/kernels`` defines the kernel, and Aeneas translates it to ``Kernels/Rust.lean``. The theorems of
``Kernels/Optimality.lean`` are about that file, and ``Axioms.lean`` prints their axioms. The crate ``rust/binding``
exposes the kernel to Python. Each test reads both sides of one boundary. ``proofs.yml`` runs the translation again and
checks that ``Rust.lean`` is the current one.
"""

import ast
import inspect
import itertools
import re
from pathlib import Path

from optimal_discretizer.domain import optimal_partition

ROOT = Path(__file__).resolve().parents[2]
KERNELS: str = (ROOT / "rust" / "kernels" / "src" / "lib.rs").read_text(encoding="utf-8")
BINDING: str = (ROOT / "rust" / "binding" / "src" / "lib.rs").read_text(encoding="utf-8")
PROOFS = ROOT / "proofs" / "OptimalDiscretizerProofs" / "Kernels"
STUB: ast.Module = ast.parse(
    (ROOT / "src" / "optimal_discretizer" / "domain" / "optimal_partition.pyi").read_text(encoding="utf-8"),
)
# The kernels that Python calls. A new kernel needs a row here, so that a reviewer sees each new crossing.
CALLED: frozenset[str] = frozenset({"optimal_starts"})


def test_each_public_function_of_the_kernels_has_a_lean_translation() -> None:
    functions = set(re.findall(r"^pub (?:const )?fn (\w+)", KERNELS, re.MULTILINE))
    translated = set(re.findall(r"^def (\w+)", (PROOFS / "Rust.lean").read_text(encoding="utf-8"), re.MULTILINE))
    assert functions >= CALLED
    assert functions <= translated


def test_the_binding_exposes_the_kernels_that_it_calls_and_nothing_else() -> None:
    exposed = set(re.findall(r"#\[pyfunction\]\s*fn (\w+)\(", BINDING))
    assert exposed == set(re.findall(r"optimal_discretizer_kernels::(\w+)\(", BINDING)) == CALLED


def test_the_binding_checks_the_shapes_before_it_calls_a_kernel() -> None:
    # The theorems assume these shapes, and a kernel that gets another shape reads out of bounds and panics.
    assert 0 < BINDING.index("check_shapes(") < BINDING.index("optimal_discretizer_kernels::optimal_starts(")


def test_each_kernel_that_python_calls_has_an_optimality_theorem_with_checked_axioms() -> None:
    optimality = (PROOFS / "Optimality.lean").read_text(encoding="utf-8")
    axioms = (PROOFS / "Axioms.lean").read_text(encoding="utf-8")
    for kernel, claim in itertools.product(sorted(CALLED), ("optimal", "float_total")):
        theorem = f"{kernel}_{claim}"
        assert re.search(rf"^theorem {theorem}\b", optimality, re.MULTILINE), theorem
        assert re.search(rf"^#print axioms [\w.]+\.{theorem}$", axioms, re.MULTILINE), theorem


def test_the_stub_gives_each_function_of_the_compiled_module_with_its_parameters() -> None:
    typed = {
        node.name: [item.arg for item in node.args.args] for node in STUB.body if isinstance(node, ast.FunctionDef)
    }
    compiled = {
        name: list(inspect.signature(function).parameters)
        for name, function in inspect.getmembers(optimal_partition, inspect.isbuiltin)
    }
    assert typed == compiled
    assert set(typed) == CALLED
