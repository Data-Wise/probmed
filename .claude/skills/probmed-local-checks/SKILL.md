---
name: probmed-local-checks
description: "How to run and report probmed's local checks: targeted testthat runs, the full suite with NOT_CRAN=true, rcmdcheck, mutation checks that prove tests can fail, and keeping roxygen2 8.x from churning files. Use whenever someone says run the tests, run rcmdcheck, local checks, check coverage, verify before a PR, or asks whether tests would catch a wrong implementation in the probmed R package."
---

# probmed local checks

Evidence beats impressions. Every check ends with a command, counts and a verdict. The detailed command recipes are in `references/recipes.md`; read it when you run a check you have not run recently.

## Pick the tier by what changed

| Change | Minimum check |
|---|---|
| Docs, prose, `.md` only | lint and link or count validators |
| One function or a test file | targeted `testthat::test_file()` for that file |
| New or changed logic in `R/` | the full suite with `NOT_CRAN=true`, plus a mutation check on the new logic |
| New export, new help topic, DESCRIPTION or NAMESPACE edit | all of the above plus `rcmdcheck` |
| Anything bound for `main` | full suite and `rcmdcheck`; hosted CI on the PR is the required gate |

## Rules that prevent the usual mistakes

- **Report counts.** "Tests pass" is not evidence. Quote tests, failed, errors, skipped, expectations and wall time.
- **`NOT_CRAN=true`.** Without it every `skip_on_cran()` test, including the Monte Carlo oracles, is silently skipped and the pass count is misleadingly low. Coverage also needs it.
- **Background long jobs.** The full suite and `rcmdcheck` take minutes. Start them once in the background with a log in the session scratchpad and read the log when notified. `rcmdcheck(quiet = TRUE)` writes nothing until it finishes, so an empty log means "still running", not "passed".
- **Judge failures against the base branch.** Read the failing assertion, then reproduce on the base before calling a failure pre-existing.
- **Roxygen churn.** The installed roxygen2 is 8.1.1 and the repo pins 7.3.3. `devtools::document()` rewrites `NAMESPACE`, many `man/` files and `DESCRIPTION`. Keep only the new topic files, revert the rest, edit `NAMESPACE` by hand, and confirm with `git status`.
- **Multi-threaded BLAS stalls `mclapply`.** Export single-thread BLAS variables before local parallel simulations.
- **Optional gates.** `scripts/check-container-local.sh` (Docker, R release, oldrel and devel) is an optional pre-flight tool. Hosted R-CMD-check on the PR to `main` stays the required gate.

## Mutation checks: do the tests have teeth?

Passing tests only matter if a wrong implementation would fail them. For new logic, patch the function with a plausible bug (flipped sign, dropped term, wrong branch) and rerun the test file; every mutant must be caught or explained.

- Patch both the namespace binding and the attached `package:probmed` environment. Under `devtools::load_all()` tests resolve internals from the attached copy, so patching only the namespace changes nothing and every mutant falsely "survives".
- Build the mutant from `deparse(fn, width.cutoff = 500L)` and a regex tolerant of line breaks, and assert the text actually changed.
- A survivor is either a missing test (add one, then rerun) or an equivalent mutant (two filters that remove the same cases). Say which, with the reason.

## Report format

```
check:   <what and why this tier>
command: <exact command>
tree:    <absolute path>
result:  tests=N failed=N errors=N skipped=N expectations=N time=Ns
verdict: pass | fail | inconclusive  (+ first failing assertion if any)
```
