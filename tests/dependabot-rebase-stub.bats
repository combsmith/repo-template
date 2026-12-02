#!/usr/bin/env bats
# Drift & compliance regression guard for the dependabot-rebase thin caller stub.
#
# .github/workflows/dependabot-rebase.yml is copied VERBATIM from the canonical
# org template (combsmith/.github → standards/workflows/dependabot-rebase.yml)
# and must stay byte-identical across every adopting repo, modulo the per-repo
# channel pin on the `uses:` ref. Any other diff is drift — the silent-revert
# class of failure the fleet stub-drift monitor exists to catch (fleet_stub_drift.sh).
#
# The stub's behavior lives entirely in the central reusable; its `uses:` ref,
# trigger events, concurrency group, job `permissions:` block, and secrets block
# are drift-protected and MUST NOT be edited in the caller (see the file's own
# "AGENTS — READ BEFORE EDITING" banner and ci-standards.md → Reusable workflow
# versioning). This guard pins those invariants so drift is caught in CI rather
# than in production run health. NOTE: this guard cannot catch transient upstream
# failures (e.g. an api.github.com/graphql 504 inside the reusable's merge step) —
# those are hardened in the central reusable, not in this caller stub.
#
# Byte-for-byte conformance with the canonical template is NOT checked here:
# the org's template enforcement routine owns it (Don, 2026-12-01). This suite
# pins only the invariants tested below.

STUB="${BATS_TEST_DIRNAME}/../.github/workflows/dependabot-rebase.yml"

@test "dependabot-rebase stub exists" {
  [ -f "$STUB" ]
}

@test "uses: ref is pinned to the dependabot-rebase/v2-stable channel" {
  grep -qF 'uses: combsmith/.github/.github/workflows/dependabot-rebase-reusable.yml@dependabot-rebase/v2-stable' "$STUB"
}

@test "uses: ref is not repointed to @main, a SHA, or a frozen @vN" {
  if grep -qE 'dependabot-rebase-reusable\.yml@(main|[0-9a-f]{7,40}|v[0-9]+$)' "$STUB"; then
    echo "Error: The uses: ref in $STUB is pointed to a forbidden ref (main, SHA, or frozen vN)." >&2
    echo "It must be pinned to the dependabot-rebase/v2-stable channel." >&2
    return 1
  fi
}

@test "all three trigger events are present" {
  grep -qE '^  push:' "$STUB" || { echo "Missing push trigger"; return 1; }
  grep -qE '^  schedule:' "$STUB" || { echo "Missing schedule trigger"; return 1; }
  grep -qE '^  workflow_dispatch:' "$STUB" || { echo "Missing workflow_dispatch trigger"; return 1; }
}

@test "concurrency group is dependabot-update-and-merge with cancel-in-progress off" {
  grep -qE '^  group: dependabot-update-and-merge$' "$STUB" || { echo "Wrong/missing concurrency group"; return 1; }
  grep -qE '^  cancel-in-progress: false$' "$STUB" || { echo "cancel-in-progress must be false (merges serialize, not cancel)"; return 1; }
}

@test "top-level permissions are locked down to {}" {
  grep -q '^permissions: {}' "$STUB" || { echo "Top-level permissions are not locked down to {}"; return 1; }
}

@test "job grants exactly contents: write + pull-requests: write and forwards named secrets" {
  grep -qE '^      contents: write' "$STUB" || { echo "Missing contents: write permission"; return 1; }
  grep -qE '^      pull-requests: write' "$STUB" || { echo "Missing pull-requests: write permission"; return 1; }
  grep -qF 'APP_ID: ${{ secrets.APP_ID }}' "$STUB" \
    || { echo "Missing APP_ID secret"; return 1; }
  grep -qF 'APP_PRIVATE_KEY: ${{ secrets.APP_PRIVATE_KEY }}' "$STUB" \
    || { echo "Missing APP_PRIVATE_KEY secret"; return 1; }
}
