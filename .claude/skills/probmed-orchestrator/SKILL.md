---
name: probmed-orchestrator
description: "Entry point for probmed R-package development work: specifying, planning, implementing, checking and adversarially reviewing estimators, sensitivity analyses, plots and tests. Invoke before responding to any request to write or change probmed code, tests or docs, run local checks (tests, rcmdcheck), or review a spec or derivation. Also use for follow-ups: re-run the checks, update the spec, fix the review findings, redo task T3, improve the previous result, continue the plan."
model: inherit
---

# probmed orchestrator

Coordinates the probmed development loop: **spec -> plan -> build (tests first) -> local checks -> adversarial review**. It routes work to `probmed-builder`, `probmed-tester` and `probmed-reviewer`, and keeps the gates that this repo's workflow depends on.

## Execution mode: subagent

The roles pass files and return reports; they do not need live messages to each other, so subagents (the `Agent` tool) fit better than an agent team.

## Agents

| Agent | subagent_type | Role | Skill | Output |
|---|---|---|---|---|
| `probmed-builder` | general-purpose | Implements one plan task, tests first | (repo conventions) | code, tests, a report with counts, optionally a commit |
| `probmed-tester` | general-purpose | Runs local checks, mutation checks | `probmed-local-checks` | a report with command, counts, time, verdict |
| `probmed-reviewer` | general-purpose | Read-only adversarial review | `probmed-math-review` | ranked findings and a verdict |

Spec drafting stays with the orchestrator session (it needs the user's decisions); use the `spec-driven-development` skill when it is available.

## Workflow

### Phase 0: intake and triage (always entered first)

Triage every prompt before doing anything else:
- Trivial, conversational, or outside probmed development (a question about R, a git status, an unrelated repo) -> answer directly and stop. Do not spawn agents.
- Probmed development work -> run the context check below and continue.

**Context check.** Look for prior work on the topic: `docs/specs/SPEC-*.md`, `tasks/plan-*.md`, `tasks/todo-*.md`, and recent commits.
- No spec -> initial run: Phase 1.
- A spec and plan exist and the request is partial ("redo T3", "rerun the checks", "address the review findings") -> partial re-run: invoke only the affected agent and pass it the existing artifact path.
- A spec exists, new scope -> new delta: write a new spec or delta spec; do not edit a shipped spec in place.

### Phase 1: prepare

1. Verify the state before anything else: `pwd`, `git branch --show-current`, `git worktree list`, `git status`. Never write code on `main` or `dev`; work on a feature branch or worktree, and do not switch branches or create worktrees unless the user asks.
2. Read the repo's `CLAUDE.md` and `.STATUS` (holds and releases are never authorized by passing checks).
3. State non-obvious assumptions in one line each before acting.

### Phase 2: specify (gated)

Draft or revise the spec in `docs/specs/` (objective, commands, structure, style, testing strategy, boundaries, success criteria, deferred items, open questions). For statistical work, send it to `probmed-reviewer` (one or two independent runs, in parallel, no shared context). Apply the accepted findings in one pass, log them in the spec's review log, and **stop for the user's approval** before planning. Do not plan or code in the same turn as the spec.

### Phase 3: plan (gated)

Write `tasks/plan-<topic>.md` and `tasks/todo-<topic>.md`: vertical slices, dependency order, each task with acceptance, a verify command and at most five files. **Stop for approval.**

### Phase 4: build, one task at a time

For each approved task: invoke `probmed-builder` with the task id, the spec path and the task's acceptance and verify lines. Then invoke `probmed-tester` for the task's verify command and, for new logic, a mutation check. Tasks run sequentially unless the plan marks them independent and their files do not overlap. Mark the task done only when the tester's counts show it. Commit per task only when the user has asked for it.

### Phase 5: finish

0. Check the reports as set out in "Data passing"; refuse any that is stale, dirty-tree or malformed and rerun the earliest such stage.
1. Full suite with `NOT_CRAN=true` and `rcmdcheck` through `probmed-tester` (background; read the logs when notified; do not start a second copy of a running job).
2. NEWS and `_pkgdown.yml` entries for user-facing additions; the NEWS section depends on the release plan, so flag the placement.
3. Leak scan, before any push or PR the user has asked for: scan the diff and the PR body for credentials (tokens, API keys, private keys, `.env` values), personal data, and destructive git commands written as plain text. Any hit stops the push; name the file and line and do not push past it.
4. Report: what changed, the counts, what was not run, and what needs the user's decision. Do not suggest merges, PRs or releases unprompted.

## Data passing: reports, `Source:` and `Verdict:`

Each role ends its final message with a report that closes with exactly these two lines, in this order, as its last lines:

```
Source: <full git sha of HEAD the role judged>
Verdict: PASS
```

`Verdict:` is `PASS` or `FAIL` (builder: tests green or not; tester: `pass` is PASS, `fail` and `inconclusive` are FAIL; reviewer: `ready to implement` is PASS, `not ready` is FAIL). The roles stay read-only or scratchpad-only, so the orchestrator saves each report verbatim as `_agents_workspace/<task>/{builder,tester,reviewer}.md` (git- and Rbuild-ignored, never committed). A report with no `Source:` line directly before its `Verdict:` line, a `Source:` that is not a commit, or a missing, duplicate or differently worded verdict is a failed stage, whatever else it says. A report written on a dirty tree (`git status --short` not empty) is also refused at Phase 5: commit (only when the user has asked) or stash, then rerun the role.

A report goes stale when files change after its `Source:`:

| Report | Stale when, since its `Source:` |
|---|---|
| `builder.md` | its `Source:` is not an ancestor-or-equal of `HEAD` (later commits are judged by the tester) |
| `tester.md` | `R/` outside roxygen (`#'`) lines, `tests/`, `data/`, `DESCRIPTION` or `NAMESPACE` changed |
| `reviewer.md` | any tracked file changed |

Check each required report before Phase 5 (`<sha>` is its `Source:`): `git merge-base --is-ancestor <sha> HEAD`; then `git diff --quiet <sha> HEAD` for `reviewer.md`, and `git diff --quiet <sha> HEAD -- tests data DESCRIPTION NAMESPACE` plus a `git diff -U0 <sha> HEAD -- R/` whose changed lines are all roxygen `#'` lines for `tester.md`. The first stale report, in pipeline order, names the stage to rerun. A rebase or amend rewrites history, so rerun every stage on the rewritten branch. Phase 5 starts only when every report required for the run is PASS and fresh.

## Boundaries

- No writes to other repositories (medfit, rmediation, the manuscript, the mediationverse) without the user's explicit per-instance permission. Read-only inspection is allowed and announced.
- Hosted R-CMD-check on a PR to `main` is the required gate; local container gates are optional.
- Passing checks never authorize a release, CRAN submission or manuscript submission.

## Error handling

- An agent fails: retry once; on a second failure continue without its result and say what is missing.
- Agents disagree: keep both results with their evidence and settle with a numeric check, not by picking one.
- Never delete conflicting data; record it with its source.
- A hook blocks an action: switch to the compliant alternative or ask the user.

## Test scenarios

1. **Normal:** "implement T4 of the sensitivity plan" -> context check finds spec and plan -> builder implements T4 -> tester reports counts and a mutation check -> orchestrator marks T4 done and reports.
2. **Follow-up:** "rerun rcmdcheck" -> partial re-run: only `probmed-tester`, with the existing log path; no builder or reviewer.
3. **Error:** the reviewer's numeric check disagrees with the author's formula -> do not pick a side; run a direct simulation, record both in the spec's review log, and ask the user if the estimand itself is in question.
