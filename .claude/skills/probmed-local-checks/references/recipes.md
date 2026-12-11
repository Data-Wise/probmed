# Command recipes

Run from the worktree root (use an absolute path in agent prompts). Put logs in the session scratchpad, never in the repo.

## Targeted tests

```bash
Rscript -e 'suppressMessages(devtools::load_all(quiet=TRUE)); testthat::test_file("tests/testthat/test-<topic>.R", reporter="summary")'
```

Counts for a file (silent reporter):

```bash
Rscript -e 'suppressMessages(devtools::load_all(quiet=TRUE)); r <- as.data.frame(testthat::test_file("tests/testthat/test-<topic>.R", reporter="silent")); cat("tests:", nrow(r), " failed:", sum(r$failed), " errors:", sum(r$error), " skipped:", sum(r$skipped), " expectations:", sum(r$nb), "\n")'
```

## Full suite (background, with NOT_CRAN)

```bash
NOT_CRAN=true Rscript -e 'suppressMessages(devtools::load_all(quiet=TRUE)); r <- as.data.frame(testthat::test_dir("tests/testthat", reporter="silent", stop_on_failure=FALSE)); cat("tests:", nrow(r), " failed:", sum(r$failed), " errors:", sum(r$error), " skipped:", sum(r$skipped), " expectations:", sum(r$nb), "\n"); bad <- r[r$failed>0 | r$error, c("file","test","failed","error")]; if (nrow(bad)) print(bad, row.names=FALSE)' > "$SCRATCH/fulltest.log" 2>&1
```

The totals line prints last; until it appears the job is still running.

## rcmdcheck (background)

```bash
Rscript -e 'res <- rcmdcheck::rcmdcheck(".", args="--no-manual", error_on="never", quiet=TRUE); cat("errors:", length(res$errors), " warnings:", length(res$warnings), " notes:", length(res$notes), "\n"); for (nm in c("errors","warnings","notes")) for (x in res[[nm]]) cat("\n[", nm, "]\n", x, "\n")' > "$SCRATCH/rcmdcheck.log" 2>&1
```

`.claude/` is in `.Rbuildignore`, so harness files do not enter the package build.

## Documentation under the pinned toolchain

Installed roxygen2 is 8.1.1; the repo pins 7.3.3 (`RoxygenNote: 7.3.3`). After `devtools::document()`:

1. `git status` to see what changed.
2. Keep new `man/*.Rd` files for your topics.
3. `git checkout -- NAMESPACE DESCRIPTION` and any unrelated `man/` files; re-apply your own `NAMESPACE` export lines and `DESCRIPTION` Imports by hand.
4. `git status` again; the diff must contain only your intended changes.

## Mutation check skeleton

```r
suppressMessages(devtools::load_all(quiet = TRUE))
ns <- asNamespace("probmed"); pe <- as.environment("package:probmed")
run <- function(fn, label, pat, rep, test_file) {
  orig <- get(fn, ns)
  txt  <- paste(deparse(orig, width.cutoff = 500L), collapse = "\n")
  m <- sub(pat, rep, txt); stopifnot(m != txt)          # the mutant must differ
  f <- eval(parse(text = m), envir = ns)
  for (e in list(ns, pe)) { if (bindingIsLocked(fn, e)) unlockBinding(fn, e); assign(fn, f, e) }
  r <- as.data.frame(testthat::test_file(test_file, reporter = "silent"))
  cat(sprintf("%-46s failed=%d errors=%d\n", label, sum(r$failed), sum(r$error)))
  for (e in list(ns, pe)) assign(fn, orig, e)           # always restore
}
```

`failed=0 errors=0` means the mutant survived: add a test or justify equivalence.

## Reading results

- A hook note about a file that was not printed is spurious; ignore it.
- The `time` shell builtin output is the wall time to quote.
