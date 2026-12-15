#!/usr/bin/env bash
# ADR-003 step R3: gh-pages deploy lock (see tasks/plan-cran-production.md, "R3 design").
#
# The lock sits on the receiving branch: a ruleset blocks updates to the target
# branch except for deploy keys, and the deploy key lives only in a protected
# environment that dev and main can use. Old workflow files push as GITHUB_TOKEN
# and do not reference the environment, so they can neither push nor read the key.
#
# DRY RUN BY DEFAULT. Nothing is changed unless you pass --apply. Applying
# repository protection is the author's action; a Claude session must not run it.
#
# Usage:
#   scripts/r3-deploy-lock.sh status                       # read-only report
#   scripts/r3-deploy-lock.sh plan   [--target test|prod]  # print the calls, change nothing
#   scripts/r3-deploy-lock.sh apply  [--target test|prod] --apply
#   scripts/r3-deploy-lock.sh env-branch add|remove <branch> --apply   # allow a branch in the environment
#   scripts/r3-deploy-lock.sh cleanup-test --apply         # remove the throwaway refs and ruleset
#
# --target test (default) uses the throwaway branch gh-pages-lock-test and the
# ruleset name r3-lock-test. --target prod uses gh-pages and r3-lock-gh-pages.
# Run the test target first and finish the safe test in the plan before prod.
#
# UNVERIFIED: that a ruleset accepts the DeployKey bypass actor type for this
# branch. Confirm in the ruleset UI; the test target exists to find out.
set -euo pipefail
export GH_PAGER=cat

REPO="${R3_REPO:-Data-Wise/probmed}"
ENV_NAME="pages-deploy"
TEST_BRANCH="gh-pages-lock-test"

cmd="${1:-status}"
shift || true
env_action=""
env_branch=""
if [ "$cmd" = "env-branch" ]; then
  env_action="${1:-}"; env_branch="${2:-}"
  shift 2 || true
fi
target="test"
apply=0
while [ $# -gt 0 ]; do
  case "$1" in
    --target) target="${2:?--target needs test or prod}"; shift 2 ;;
    --apply) apply=1; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

case "$target" in
  test) BRANCH="$TEST_BRANCH"; RULESET="r3-lock-test" ;;
  prod) BRANCH="gh-pages"; RULESET="r3-lock-gh-pages" ;;
  *) echo "--target must be test or prod" >&2; exit 2 ;;
esac

command -v gh >/dev/null || { echo "gh is required" >&2; exit 2; }

# Like run, but report an already-exists style failure and carry on (safe reruns).
soft() {
  echo "+ $*"
  if [ "$apply" -eq 1 ]; then
    if ! out="$("$@" 2>&1)"; then echo "  (continuing: $(printf '%s' "$out" | head -1))"; fi
  fi
}

# Print a mutating command; run it only with --apply.
run() {
  echo "+ $*"
  if [ "$apply" -eq 1 ]; then
    "$@"
  fi
}

status() {
  echo "== repo: $REPO"
  echo "== rulesets"
  gh api "repos/$REPO/rulesets" --jq '.[] | {id, name, target, enforcement}'
  echo "== environments"
  gh api "repos/$REPO/environments" \
    --jq '.environments[]? | {name, deployment_branch_policy}'
  echo "== deploy keys (titles only)"
  gh api "repos/$REPO/keys" --jq '.[] | {id, title, read_only}'
  echo "== gh-pages protection"
  gh api "repos/$REPO/branches/gh-pages/protection" 2>&1 | head -1 || true
}

ruleset_body() {
  # Block update, deletion and non-fast-forward on the target branch; deploy keys bypass.
  cat <<EOF
{
  "name": "$RULESET",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["refs/heads/$BRANCH"], "exclude": [] } },
  "rules": [ { "type": "update" }, { "type": "deletion" }, { "type": "non_fast_forward" } ],
  "bypass_actors": [ { "actor_id": null, "actor_type": "DeployKey", "bypass_mode": "always" } ]
}
EOF
}

apply_lock() {
  echo "== target: $target (branch $BRANCH, ruleset $RULESET, environment $ENV_NAME)"
  if [ "$apply" -eq 0 ]; then echo "(dry run: pass --apply to execute)"; fi

  if [ "$target" = "test" ]; then
    # The throwaway branch starts from the current dev tip; it holds no site content.
    sha="$(gh api "repos/$REPO/git/ref/heads/dev" --jq .object.sha)"
    soft gh api --silent -X POST "repos/$REPO/git/refs" -f "ref=refs/heads/$BRANCH" -f "sha=$sha"
  fi

  # Environment: only dev and main may use it.
  run gh api --silent -X PUT "repos/$REPO/environments/$ENV_NAME" \
    -F "deployment_branch_policy[protected_branches]=false" \
    -F "deployment_branch_policy[custom_branch_policies]=true"
  for b in dev main; do
    soft gh api --silent -X POST "repos/$REPO/environments/$ENV_NAME/deployment-branch-policies" \
      -f "name=$b" -f "type=branch"
  done

  # Deploy key: generated in a temp dir, added with write access, stored as an
  # environment secret, then the private key file is shredded. Not printed.
  echo "+ ssh-keygen -t ed25519 (temp dir) -> add deploy key -> gh secret set DEPLOY_KEY --env $ENV_NAME -> rm key"
  have_secret="$(gh api "repos/$REPO/environments/$ENV_NAME/secrets" --jq '[.secrets[]?.name] | index("DEPLOY_KEY")' 2>/dev/null || echo null)"
  if [ "$have_secret" != "null" ] && [ -n "$have_secret" ]; then
    echo "  (DEPLOY_KEY already set on $ENV_NAME; skipping key creation)"
  elif [ "$apply" -eq 1 ]; then
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    ssh-keygen -q -t ed25519 -N "" -C "r3 gh-pages deploy $(date +%Y-%m-%d)" -f "$tmp/key"
    gh api -X POST "repos/$REPO/keys" \
      -f "title=r3 gh-pages deploy $(date +%Y-%m-%d)" -f "key=$(cat "$tmp/key.pub")" -F "read_only=false" >/dev/null
    gh secret set DEPLOY_KEY --repo "$REPO" --env "$ENV_NAME" < "$tmp/key"
    rm -rf "$tmp"
    trap - EXIT
  fi

  # Ruleset on the target branch.
  echo "+ gh api -X POST repos/$REPO/rulesets --input - (body below)"
  ruleset_body
  existing="$(gh api "repos/$REPO/rulesets" --jq ".[] | select(.name==\"$RULESET\") | .id")"
  if [ -n "$existing" ]; then
    echo "  (ruleset $RULESET already exists, id $existing; skipping)"
  elif [ "$apply" -eq 1 ]; then
    ruleset_body | gh api --silent -X POST "repos/$REPO/rulesets" --input -
  fi

  if [ "$target" = "test" ]; then
    cat <<EOF

Next (not done by this script): run the safe test in tasks/plan-cran-production.md
against $BRANCH, then run cleanup-test --apply.
EOF
  else
    cat <<EOF

Next (not done by this script): after the lock is applied, watch the first deploy from
dev and confirm it succeeds. Page removal (R3) and the source cutover (R4) are separate steps.
To undo the lock, delete the ruleset $RULESET in the repository settings.
EOF
  fi
}

cleanup_test() {
  echo "== removing the test ruleset and branch ($RULESET, $TEST_BRANCH)"
  if [ "$apply" -eq 0 ]; then echo "(dry run: pass --apply to execute)"; fi
  id="$(gh api "repos/$REPO/rulesets" --jq ".[] | select(.name==\"r3-lock-test\") | .id")"
  if [ -n "$id" ]; then run gh api --silent -X DELETE "repos/$REPO/rulesets/$id"; fi
  soft gh api --silent -X DELETE "repos/$REPO/git/refs/heads/$TEST_BRANCH"
  for ref in $(gh api "repos/$REPO/git/matching-refs/heads/r3-lock-test-" --jq '.[].ref'; \
               gh api "repos/$REPO/git/matching-refs/tags/r3-lock-test-" --jq '.[].ref'); do
    soft gh api --silent -X DELETE "repos/$REPO/git/$ref"
  done
  echo "Also remove any temporary environment branch policy with: env-branch remove <branch> --apply"
  echo "The deploy key and the $ENV_NAME environment are shared with prod; remove them only if abandoning the lock."
}

env_branch_policy() {
  if [ -z "$env_branch" ] || [ "$env_branch" = "dev" ] || [ "$env_branch" = "main" ]; then
    echo "refusing: give a throwaway branch name (not dev or main)" >&2; exit 2
  fi
  case "$env_action" in
    add) soft gh api --silent -X POST "repos/$REPO/environments/$ENV_NAME/deployment-branch-policies" \
           -f "name=$env_branch" -f "type=branch" ;;
    remove)
      pid="$(gh api "repos/$REPO/environments/$ENV_NAME/deployment-branch-policies" \
        --jq ".branch_policies[] | select(.name==\"$env_branch\") | .id")"
      if [ -n "$pid" ]; then
        run gh api --silent -X DELETE "repos/$REPO/environments/$ENV_NAME/deployment-branch-policies/$pid"
      else
        echo "no policy named $env_branch"
      fi ;;
    *) echo "usage: $0 env-branch add|remove <branch> [--apply]" >&2; exit 2 ;;
  esac
}

case "$cmd" in
  env-branch) env_branch_policy ;;
  status) status ;;
  plan) apply=0; apply_lock ;;
  apply) apply_lock ;;
  cleanup-test) cleanup_test ;;
  *) echo "usage: $0 status | plan | apply | cleanup-test [--target test|prod] [--apply]" >&2; exit 2 ;;
esac
