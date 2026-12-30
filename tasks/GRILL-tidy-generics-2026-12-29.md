# GRILL: shared `tidy()` in RMediation, `tidy()` and `glance()` exported by medfit

Date: 2026-12-29. Source: rule 7 of `PROPOSAL-mediationverse-api-2026-12-29.md`. The author approved both changes on 2026-12-29; no code before he approves the spec.

## Found in the code before the questions

- RMediation defines its own `tidy()`. After `library(broom)` and then `library(RMediation)`, `tidy()` fails on an `lm()` fit and on medfit objects. In the other order RMediation's own `tidy(logLik)` fails.
- That generic was a choice: RMediation dropped `generics` to cut its dependencies. `generics` itself needs only `methods`.
- broom 1.0.13 has no method for `logLik`, so there is no conflict with RMediation's method.
- medfit registers its method for every S7 object; other packages' S7 objects get "not implemented for this S7 object type".
- With `generics` imported (scratch copy), all orders of loading work and `tidy(logLik)` gives the same numbers.

## Decisions

1. **When does the RMediation fix ship?** A small GitHub release (1.13.1) now; CRAN with the author's next submission. Reason: the CRAN version 1.11.3 breaks `tidy()` for `lm()` fits when broom is loaded first, so waiting is too slow, but a CRAN submission carries everything since 1.11.3 and stays on hold. Accepted cost: most CRAN users keep the bug until then.
2. **Dependency:** RMediation imports `generics` again and re-exports its `tidy()`. Rejected: no longer exporting `tidy()`, because documented calls would stop. Accepted cost: one more dependency, against the earlier choice to have fewer.
3. **medfit's interval switch:** a written `conf_int = FALSE` leaves the limits out, also for bootstrap results; with nothing written the output stays as it is. Rejected: the same default for every type (breaks code that reads the limits), and exporting the flaw. Accepted cost: the default differs between result types, and the help says so.
4. **When does the medfit part ship?** With medfit's next release, not one of its own. Found during the questions: `tidy()` on a `BootstrapResult` ignores `conf_level`, so 90% limits asked for are the 95% ones, without a message. **This is a deliberate exception to rule 9** (a fix of a wrong result ships at once), decided by the author. Accepted cost: the silent wrong level stays until then; `confint(level = )` is right today.
5. **Who builds the RMediation fix, and how far?** A session of its own in the RMediation repository, up to the GitHub release of 1.13.1 when all checks are green. No CRAN. It starts only after the author approved the spec.

## Second round, on rev 2 of the spec

6. **CRAN order:** RMediation 1.13.1 or later goes to CRAN before any medfit with the exported `tidy()`. Both are on hold there now. Accepted cost: RMediation's hold can delay a medfit CRAN release.
7. **Unknown arguments of medfit's `tidy()`,** such as the typo `conf_levl`: a warning that names the argument; the result still comes back. Rejected: an error (stops scripts), and leaving it.
8. **A written `conf_level` turns the limits on for every medfit result type,** unless `conf_int = FALSE` is also written. Against the recommendation, which was to leave fits as broom does it. Accepted cost: such calls gain two columns, and differ from broom.
9. **Approval:** not yet. Codex and Neon review the corrected spec first; nothing starts in RMediation until then.

## Open

The review of the spec found that part B must not reach CRAN before part A; this is now decision 6. The author approved rev 4 of the spec on 2026-12-29, with the RMediation session up to the GitHub release 1.13.1. It is not started yet: the app cannot start one in another folder over Remote Control. medfit's session decides which release carries its part.
