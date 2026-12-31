# GRILL: open items of ADR-006 and the residual SD spec

Date: 2026-12-31. Targets: `docs/decisions/ADR-006-sem-residual-variances.md`, `tasks/SPEC-residual-sd-draws-2026-12-30.md` (rev 5). Answers are the author's.

## Decisions

1. **SEM fits (lavaan, `fit_sem()`) are in 0.13.0, with the limits stated.** Not chosen: a warning for few rows; `lm()` and `glm()` only. Accepted cost: small samples stay too narrow (82% with 20 rows and three covariates), and right models with a fixed or labeled variance get a warning.
2. **The standardized-extract bug is fixed in 0.13.0,** with a test and a commit of its own. Not chosen: a patch 0.12.1; documentation only. Accepted cost: released versions stay wrong for this rare case until then.
3. **probmed respects a stated 0 (`M1 ~~ 0*M2` in medfit) in 0.13.0.** The recommendation was a separate change that 0.13.0 does not wait for; the author chose otherwise. This limits decision 6 of ADR-006 ("0.13.0 does not wait for medfit") to the variance work. Not chosen: ignore it with a warning.
4. **For decision 3, 0.13.0 waits for reviewed code on medfit's `dev`,** not for its release; the variance work goes ahead meanwhile. Not chosen: final names with a mock extract; medfit's release (possible deadlock, because medfit wants probmed's side on `dev` first).
5. **medfit records the source of each residual variance, in the same release as `residual_cov`.** The recommendation was a later release; the author chose otherwise. Accepted cost: that medfit release grows. The medfit session may plan it; building and releasing it follow the author's word there.
6. **0.13.0 uses medfit's variance record if it is on medfit's `dev` in time, and does not wait for it.** The name rule stays for extracts without the record. Not chosen: wait for it; next version only.
7. **The manuscript stays as it is, with the probmed version it uses.** Read-only check of `pmed.qmd`: one interval of the default method, for the Imagery data. With drawn SDs it moves from .641 to .715 to .640 to .717 (200,000 draws by the formulas), and its sentence that the limits differ from those of MBCO by less than 0.01 still holds. Not chosen: rerun with 0.13.0; one added sentence.

## Open Questions

- Rev 5 of the spec, with the tightened name rule (decision 4 of ADR-006), is approved when the author starts the build.
- A stated 0 needs a short spec of its own. medfit's names are decided (2026-12-31): `residual_cov`, a list with the data frame `pairs` (`m1`, `m2`, `stated`, `status`, `covariance`, `correlation`, `sample_correlation`, `reason`); `status` is `"estimated"`, `"zero"`, `"fixed"` or `"not_computed"`; `covariance` is 0, not `NA`, for the last-named and for `"zero"`, so read `status`. They change only if medfit's code review finds a fault.
