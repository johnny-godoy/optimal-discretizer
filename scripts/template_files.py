"""The files that the Copier template owns and that the size and workaround checks leave to the template.

The project comes from the template ``modern-py``. A change of a template file here conflicts with the next
``copier update``, so a finding in one of these files is fixed in the template and not in this repository. When the
template fixes the cause, remove the file from the list.
"""

# Each file has a finding of check_size.py, check_ignore_repeats.py or check_tool_ignores.py.
TEMPLATE_FILES = frozenset(
    {
        ".github/scripts/ci_report.py",
        ".semgrepignore",
        "scripts/build_docs.py",
        "scripts/check_abstractions.py",
        "scripts/check_commits.py",
        "scripts/check_contract_overlap.py",
        "scripts/check_fragment.py",
        "scripts/check_new_clones.py",
        "scripts/compile_ignores.py",
        "scripts/mutation.py",
        "tests/unit/scripts/test_check_commits.py",
        "tests/unit/scripts/test_check_fragment.py",
        "tests/unit/scripts/test_check_new_clones.py",
    },
)
