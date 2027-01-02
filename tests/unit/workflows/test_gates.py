"""Check the workflows whose jobs the ruleset requires and a pull request can skip."""

from pathlib import Path
from typing import Any

import pytest
import yaml

WORKFLOWS = Path(__file__).resolve().parents[3] / ".github" / "workflows"


def _read(file_name: str) -> dict[Any, Any]:
    workflow: dict[Any, Any] = yaml.safe_load((WORKFLOWS / file_name).read_text(encoding="utf-8"))
    return workflow


@pytest.mark.parametrize("file_name", ["proofs.yml", "rust.yml"])
def test_a_pull_request_and_a_push_run_the_proofs_for_the_same_paths(file_name: str) -> None:
    workflow = _read(file_name)
    (step,) = workflow["jobs"]["changes"]["steps"]
    (paths,) = yaml.safe_load(step["with"]["filters"]).values()
    assert paths == workflow[True]["push"]["paths"]  # PyYAML reads the key `on` as True


@pytest.mark.parametrize("file_name", ["proofs.yml", "rust.yml"])
def test_a_failed_path_filter_runs_the_proofs(file_name: str) -> None:
    # GitHub counts a skipped job as a pass, so only the answer "false" may skip a required job.
    workflow = _read(file_name)
    (output,) = workflow["jobs"]["changes"]["outputs"]
    conditions = {job["if"] for job_id, job in workflow["jobs"].items() if job_id != "changes"}
    assert conditions == {f"${{{{ !cancelled() && needs.changes.outputs.{output} != 'false' }}}}"}


@pytest.mark.parametrize("file_name", ["proofs.yml", "rust.yml"])
def test_each_path_of_a_filter_exists(file_name: str) -> None:
    # A path that a rename left behind matches nothing, and the proofs then skip a change that can break them.
    root = WORKFLOWS.parents[1]
    paths: list[str] = _read(file_name)[True]["push"]["paths"]
    assert [path for path in paths if not any(root.glob(path))] == []
