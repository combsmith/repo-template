#!/usr/bin/env bats
# Drift & compliance regression guard for the persona-mention thin caller stub.
#
# .github/workflows/persona-mention.yml is copied VERBATIM from the canonical
# org template (combsmith/.github → standards/workflows/persona-mention.yml)
# and must stay byte-identical across every adopting repo, modulo the per-repo
# channel pin on the `uses:` ref. Any other diff is drift — the silent-revert
# class of failure the fleet stub-drift monitor exists to catch (fleet_stub_drift.sh).
#
# The stub's behavior lives entirely in the central reusable; its `uses:` ref,
# trigger events, and job `permissions:` block are drift-protected and MUST NOT
# be edited in the caller (see the file's own "AGENTS — READ BEFORE EDITING"
# banner and ci-standards.md → Centralization tiers). This guard pins those
# invariants so drift is caught in CI rather than by the compliance audit.
#
# Byte-for-byte conformance with the canonical template is NOT checked here:
# the org's template enforcement routine owns it (Don, 2026-12-01). This suite
# pins only the invariants tested below.

STUB="${BATS_TEST_DIRNAME}/../.github/workflows/persona-mention.yml"

@test "persona-mention stub exists" {
  [ -f "$STUB" ]
}

@test "uses: ref is pinned to the persona-mention/v1-stable channel" {
  grep -qF 'uses: combsmith/.github/.github/workflows/persona-mention-reusable.yml@persona-mention/v1-stable' "$STUB"
}

@test "uses: ref is not repointed to @main, a SHA, or a frozen @vN" {
  if grep -qE 'persona-mention-reusable\.yml@(main|[0-9a-f]{7,40}|v[0-9]+)([[:space:]]|$)' "$STUB"; then
    echo "Error: The uses: ref in $STUB is pointed to a forbidden ref (main, SHA, or frozen vN)." >&2
    echo "It must be pinned to the persona-mention/v1-stable channel." >&2
    return 1
  fi
}

@test "all four trigger events are present" {
  grep -qE '^  issue_comment:' "$STUB" || { echo "Missing issue_comment trigger"; return 1; }
  grep -qE '^  pull_request_review_comment:' "$STUB" || { echo "Missing pull_request_review_comment trigger"; return 1; }
  grep -qE '^  discussion_comment:' "$STUB" || { echo "Missing discussion_comment trigger"; return 1; }
  grep -qE '^  pull_request:' "$STUB" || { echo "Missing pull_request trigger"; return 1; }
  grep -qE '^    types: \[opened, ready_for_review, reopened\]' "$STUB" \
    || { echo "Missing pull_request opened/ready_for_review/reopened types"; return 1; }
}

@test "pull_request does not subscribe synchronize or review_requested" {
  if grep -qE '^    types: \[.*(synchronize|review_requested)' "$STUB"; then
    echo "pull_request must not subscribe synchronize or review_requested (dead triggers)"
    return 1
  fi
}

@test "top-level permissions are locked down to {}" {
  grep -q '^permissions: {}' "$STUB" || { echo "Top-level permissions are not locked down to {}"; return 1; }
}

@test "job grants contents/issues/pull-requests read and inherits secrets" {
  grep -qE '^      contents: read' "$STUB" || { echo "Missing contents: read permission"; return 1; }
  grep -qE '^      issues: read' "$STUB" || { echo "Missing issues: read permission"; return 1; }
  grep -qE '^      pull-requests: read' "$STUB" || { echo "Missing pull-requests: read permission"; return 1; }
  grep -qE '^    secrets: inherit' "$STUB" || { echo "Missing secrets: inherit"; return 1; }
}
