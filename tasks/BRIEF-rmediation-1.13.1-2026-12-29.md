# Brief: RMediation 1.13.1, one shared `tidy()`

For a session in the worktree `/Users/davood/.git-worktrees/rmediation/feature-tidy-generics`, branch `feature/tidy-generics`, cut from `dev` at d2350d1. It exists already: do not make another one.

Build Part A of the approved spec and release it as 1.13.1 on GitHub. Before anything else read:

- `/Users/davood/.worktree/probmed/elated-volhard-a42193/tasks/SPEC-tidy-generics-2026-12-29.md`, Part A only. It has the change and the tests, and is the authority.
- `GRILL-tidy-generics-2026-12-29.md` in the same folder, decisions 1, 2, 5 and 6.
- RMediation's own `CLAUDE.md`, "Releasing".

The first two are in another repository (probmed): read them, never edit them.

**Authorized by the author (2026-12-29):** everything up to the GitHub release 1.13.1: merging your own PRs into `dev`, the release PR and its merge into `main`, the tag and the release, once every check is green and an adversarial review of the code is clean.

**Not authorized:** CRAN, `--admin` merges, force-pushes, changes to branch protection, writes in another repository, other changes in RMediation.

**Steps**

1. Write the tests first and see them fail on the old code. Then make the change.
2. Run the full suite and `R CMD check`, also with medfit 0.21.3 from CRAN; build the site. No CI job there runs R 4.1, the oldest supported version: check it in a container (for example `rocker/r-ver:4.1.3`), at least the installation and the new `tidy()` tests. If that is not possible, report it as not checked. Before the version bump run the pre-release matrix that `CLAUDE.md` asks for.
3. Get an adversarial review of the code before the merge into `main`: Codex `gpt-6.3-astra`, medium effort, in a private copy; agy Neon xhigh with all text inlined and no tools. Verify each finding before acting on it.
4. Release with the repository's scripts and rules (`Ships: #N` line in the release PR, merge back to `dev`, `.STATUS`).
5. Check the live site and a clean install from the tag: `library(broom); library(RMediation); tidy(lm(mpg ~ wt, mtcars))`.

**Stop and ask** if a finding needs a change to the spec, a check stays red, or anything outside this brief is needed.

**Done:** 1.13.1 is the latest GitHub release, `main` is green, `dev` has the merge-back, the clean install works. Report counts, review verdicts, links and what was not checked, in plain, short US English.
