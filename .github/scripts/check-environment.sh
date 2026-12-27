#!/usr/bin/env bash
set -euo pipefail

# Checks that nobody can release without an approval. GitHub creates a missing environment without
# protection when a job names it, so the protection is read before the job, and again in it.
if ! environment=$(gh api "repos/$GITHUB_REPOSITORY/environments/hex"); then
  echo '::error::Cannot read the environment hex. An administrator has to create it.'
  exit 1
fi
if ! jq -e '.name == "hex" and .can_admins_bypass == false
  and .deployment_branch_policy != null
  and any(.protection_rules[]?; .type == "required_reviewers" and (.reviewers | length > 0))' \
  <<<"$environment" >/dev/null; then
  echo '::error::The environment hex needs required reviewers, no bypass for administrators' \
    'and a list of allowed branches.'
  exit 1
fi
echo 'A release needs an approval.'
