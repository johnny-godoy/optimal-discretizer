"""Check the order and the safety of the jobs in ``release.yml``."""

from pathlib import Path
from typing import Any

import pytest
import yaml
from scripts.fixed_command import run_with_input

ROOT = Path(__file__).resolve().parents[3]
JOBS: dict[str, Any] = yaml.safe_load((ROOT / ".github" / "workflows" / "release.yml").read_text(encoding="utf-8"))[
    "jobs"
]


def _pushing_step(job: str) -> dict[str, Any]:
    steps: list[dict[str, Any]] = [step for step in JOBS[job]["steps"] if "git push" in step.get("run", "")]
    assert len(steps) == 1
    return steps[0]


def test_the_tag_comes_after_every_check_and_before_every_upload() -> None:
    # A tag that is pushed first names a release that does not exist if a check of the built files then fails.
    assert {"wheels", "check"} <= set(JOBS["tag"]["needs"])
    assert "refs/heads/main" not in _pushing_step("version")["run"]
    assert "tags" not in _pushing_step("version")["run"]
    for upload in ("github-release", "publish"):
        assert "tag" in JOBS[upload]["needs"]


def test_the_tag_job_fetches_the_parents_of_the_release_commit() -> None:
    # A shallow clone cannot prove that the push to main is a fast-forward.
    (checkout,) = [step for step in JOBS["tag"]["steps"] if step.get("uses", "").startswith("actions/checkout@")]
    assert checkout["with"]["fetch-depth"] == 0


def test_the_release_starts_only_after_the_ci_run_of_a_push_or_by_hand() -> None:
    # The branch filter of workflow_run reads the branch name of the CI run, which a fork chooses.
    assert "github.event.workflow_run.event == 'push'" in JOBS["version"]["if"]


def test_the_release_writes_the_attestations_that_uv_publish_uploads_and_then_checks_them() -> None:
    # uv publish creates no attestation, so without the attest step PyPI gets files with no provenance.
    steps = [step.get("uses", "") + step.get("run", "") for step in JOBS["publish"]["steps"]]
    (attest,) = [position for position, step in enumerate(steps) if step.startswith("astral-sh/attest-action@")]
    (upload,) = [position for position, step in enumerate(steps) if step.startswith("uv publish")]
    assert attest < upload
    assert any("/provenance" in step.get("run", "") for step in JOBS["verify"]["steps"])


@pytest.mark.parametrize("job", ["version", "tag"])
def test_the_push_token_reaches_git_through_the_credential_helper_only(job: str) -> None:
    # The checkout keeps no token, so the push works only if git accepts the helper of the step.
    environment = _pushing_step(job)["env"]
    configuration = [f"{name}={value}" for name, value in environment.items() if name.startswith("GIT_CONFIG")]
    fill = ["git", "credential", "fill"]
    answer = run_with_input(
        ["env", "GIT_CONFIG_GLOBAL=/dev/null", "GIT_CONFIG_NOSYSTEM=1", "PUSH_TOKEN=example", *configuration, *fill],
        "protocol=https\nhost=github.com\n\n",
        timeout_seconds=10,
    )
    assert "username=x-access-token\npassword=example\n" in answer.stdout
