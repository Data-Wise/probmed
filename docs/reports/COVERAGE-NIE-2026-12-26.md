# Coverage of the natural indirect effect intervals, 2026-12-26

How often do the 95% intervals of `pmed()` contain the true natural indirect effect (NIE), and the true P_med? The study was run once,
for release 0.8.0 (#191). There is no pass or fail: every cell is reported, and readers decide what is good enough for their use.

## What it shows

1. **NIE, N = 250 or 1000, outcome not rare: close to 95%.** Coverage is .939 to .963 over 38 cells, and every dataset gives an interval. The three
   bootstraps are alike.
2. **Gaussian mediator and outcome, N = 1000: slightly low,** .939 to .945 for all four methods. The upper end of the 95% range is .949 for the parametric bootstrap,
   just under .95, and .950 to .954 for the others. The methods share the same 2,000 datasets and mostly miss on the same ones (106 to 109 of the 122 that the parametric bootstrap misses),
   so this is one piece of evidence, not four. It is either a small shortfall or chance; this study cannot tell which.
3. **N = 50 depends on the design.** With a binary mediator the intervals are too wide (coverage .988 to 1.000 when there is one). With a Gaussian mediator, coverage is
   .935 to .951 where the outcome is not rare. In the designs with a binary variable (other than the rare outcome below), the nonparametric and model bootstraps give no interval for 5% to 22% of the datasets.
4. **Rare outcome (5%): below N = 1000 the nonparametric and model bootstraps rarely give an interval.**
    * N = 50: the nonparametric and model bootstraps never give one. The parametric bootstrap gives one for 36% of the datasets.
    * N = 250: the nonparametric and model bootstraps give one for 25%. The parametric bootstrap gives one for 98%, with coverage .948 when there is one. It checks the original fit for
      separation, but it never refits the models, so it has no check on its draws.
    * N = 1000: all three always give one, with coverage .939 to .950. The nonparametric bootstrap is the low one, with a 95% range of .927 to .949.
5. **Misses are lopsided when there is an effect.** In all 29 cells with an effect, N of 250 or more and an interval for every dataset, the interval lies below the true value more often than above it.
6. **P_med intervals from the parametric and nonparametric bootstraps are too wide in large samples.** At N = 1000 they cover .969 to .999, and with an effect they are 1.2 to 1.6 times as wide as those of the
   model bootstrap. The known cause is that each draw simulates P_med with `n_sim` pairs of outcomes, which adds noise. The NIE is computed exactly, so its intervals do not have this problem.
   For a binary outcome, P_med = (NIE + 1) / 2, so `(limits of the NIE + 1) / 2` is an interval for P_med with exactly the NIE coverage below. That is a
   fact about these results, not a method of the package.

7. **Seven cells are low: their whole 95% range is below .95** (complete intervals).

    | Effect | Design | N | Method | Coverage |
    |---|---|---|---|---|
    | NIE | Gaussian M, binary Y (50%) | 50 | parametric (the default) | .935 [.923, .945] |
    | NIE | Gaussian M, Gaussian Y | 50 | nonparametric | .936 [.924, .946] |
    | NIE | Gaussian M, Gaussian Y | 1000 | parametric (the default) | .939 [.928, .949] |
    | NIE | Gaussian M, binary Y (5%) | 1000 | nonparametric | .939 [.927, .949] |
    | P_med | Gaussian M, Gaussian Y | 1000 | model | .934 [.923, .945] |
    | P_med | Gaussian M, Gaussian Y | 1000 | MBCO | .939 [.927, .949] |
    | P_med | Gaussian M, binary Y (50%) | 50 | parametric (the default) | .939 [.928, .949] |

   With exact 95% intervals, one or two such cells in 60 would be expected by chance for each effect. Cells of the same design and N share their datasets, so they are not separate evidence.
   MBCO uses no random draws, so bootstrap noise does not explain its low cell.

The model bootstrap's P_med intervals repeat the October study on the same datasets: all limits agree to 4e-16. Its .934 for the Gaussian design at N = 1000 is therefore the October result again,
not a second finding.

## What was run

| | |
|---|---|
| Datasets | 2,000 in each of 60 cells; nominal level 95%; standard error of a coverage about .005 |
| Designs 1 to 5 | those of the October study ([report](CALIBRATION-2026-10-14.md), T22 rerun), made again from its files and base seed 20261015, at N = 50, 250 and 1000 |
| Methods | the parametric, nonparametric and model bootstraps with `n_boot` = 1000 and `n_sim` = 10000; `"mbco"` for design 1 |
| No effect | designs 3 and 4 with a = 0 and b = 0.4, at N = 250 and 1000 (12 cells). This is a single null: one path is 0, not both |
| True NIE | 0.2, 0.0104586, 0.0470488, 0.0487867 and 0.0117443 for designs 1 to 5, computed from the generating values without the package |
| Package | probmed 0.7.6.9000 at `fdeb1c0e`. The interval code is the same at `45f4a73f`, which only adds `confint()` and `as.data.frame()` |
| Versions | R 4.4.0, medfit 0.21.3, S7 1.0.1, nloptr 2.2.1, lpSolve 5.6.23, MASS 7.3-66 |
| Computer | Hopper, jobs 4383783 (pilot, part of the run), 4383961 and 4384421: 600 tasks, all completed, 196 core-hours |
| Files | `scripts/coverage-nie/`: settings fixed before the run (`manifest.dcf`), code, and the summary with every number (`results/`). The results for each dataset are on Hopper in `~/probmed-nie-080/parts` |

## How to read the tables

* **Complete:** the share of datasets with a usable interval: finite, ordered, and marked "ok" by methods that have a status (for `"mbco"`, a verified limit). Runs that stop because of
  separation have none.
* **Coverage, complete intervals:** what a user sees who got an interval. **All datasets** counts a missing interval as a miss. Brackets are exact 95% ranges.
* The truth is the value for the observed covariate rows. The next column gives both coverages for the population value instead; they differ by at most .002 among complete intervals and .001 over all datasets.
* **Too low, too high:** how often a complete interval lies entirely below or above the truth.

3,966 of the 120,000 runs stopped because of separation. In 5,631 others, fewer than 99% of the refits were usable, so no interval was given. There were no other errors.

## Limits

* No cell has both paths equal to 0. Coverage there is a separate open question (#47).
* One mediator, a binary treatment, correctly specified models and logit links only. Nothing here covers parallel mediators, an `X:M` interaction or a transformed variable.
* The parametric bootstrap's normal draws differ between Linux and macOS, so its numbers will not repeat digit for digit on a Mac.

## Every cell

### Natural indirect effect

| Design | N | Method | Complete | Coverage, complete intervals | Coverage, all datasets | Same, population value | Too low | Too high | Mean width |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Gaussian M, Gaussian Y | 50 | parametric | 100.00% | 0.944 [0.933, 0.954] | 0.944 [0.933, 0.954] | 0.944 / 0.944 | 0.047 | 0.009 | 0.5907 |
| Gaussian M, Gaussian Y | 50 | nonparametric | 100.00% | 0.936 [0.924, 0.946] | 0.936 [0.924, 0.946] | 0.936 / 0.936 | 0.051 | 0.013 | 0.5850 |
| Gaussian M, Gaussian Y | 50 | model | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.044 | 0.009 | 0.5962 |
| Gaussian M, Gaussian Y | 50 | MBCO | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.039 | 0.015 | 0.5946 |
| Gaussian M, Gaussian Y | 250 | parametric | 100.00% | 0.945 [0.934, 0.955] | 0.945 [0.934, 0.955] | 0.945 / 0.945 | 0.036 | 0.018 | 0.2375 |
| Gaussian M, Gaussian Y | 250 | nonparametric | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.036 | 0.018 | 0.2368 |
| Gaussian M, Gaussian Y | 250 | model | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.038 | 0.017 | 0.2378 |
| Gaussian M, Gaussian Y | 250 | MBCO | 100.00% | 0.950 [0.939, 0.959] | 0.950 [0.939, 0.959] | 0.950 / 0.950 | 0.031 | 0.019 | 0.2381 |
| Gaussian M, Gaussian Y | 1000 | parametric | 100.00% | 0.939 [0.928, 0.949] | 0.939 [0.928, 0.949] | 0.939 / 0.939 | 0.035 | 0.025 | 0.1166 |
| Gaussian M, Gaussian Y | 1000 | nonparametric | 100.00% | 0.941 [0.929, 0.950] | 0.941 [0.929, 0.950] | 0.941 / 0.941 | 0.035 | 0.025 | 0.1165 |
| Gaussian M, Gaussian Y | 1000 | model | 100.00% | 0.941 [0.929, 0.950] | 0.941 [0.929, 0.950] | 0.941 / 0.941 | 0.035 | 0.025 | 0.1167 |
| Gaussian M, Gaussian Y | 1000 | MBCO | 100.00% | 0.945 [0.934, 0.954] | 0.945 [0.934, 0.954] | 0.945 / 0.945 | 0.031 | 0.025 | 0.1170 |
| Gaussian M, binary Y (5%) | 50 | parametric | 36.15% | 0.999 [0.992, 1.000] | 0.361 [0.340, 0.382] | 0.999 / 0.361 | 0.000 | 0.001 | 0.1521 |
| Gaussian M, binary Y (5%) | 50 | nonparametric | 0.00% | none | 0.000 [0.000, 0.002] | none / 0.000 | none | none | none |
| Gaussian M, binary Y (5%) | 50 | model | 0.00% | none | 0.000 [0.000, 0.002] | none / 0.000 | none | none | none |
| Gaussian M, binary Y (5%) | 250 | parametric | 97.80% | 0.948 [0.938, 0.958] | 0.927 [0.915, 0.938] | 0.948 / 0.927 | 0.031 | 0.021 | 0.0412 |
| Gaussian M, binary Y (5%) | 250 | nonparametric | 24.75% | 0.949 [0.926, 0.967] | 0.235 [0.217, 0.254] | 0.949 / 0.235 | 0.030 | 0.020 | 0.0374 |
| Gaussian M, binary Y (5%) | 250 | model | 25.40% | 0.965 [0.945, 0.979] | 0.245 [0.226, 0.264] | 0.965 / 0.245 | 0.018 | 0.018 | 0.0381 |
| Gaussian M, binary Y (5%) | 1000 | parametric | 100.00% | 0.950 [0.939, 0.959] | 0.950 [0.939, 0.959] | 0.950 / 0.950 | 0.030 | 0.021 | 0.0170 |
| Gaussian M, binary Y (5%) | 1000 | nonparametric | 100.00% | 0.939 [0.927, 0.949] | 0.939 [0.927, 0.949] | 0.939 / 0.939 | 0.047 | 0.015 | 0.0162 |
| Gaussian M, binary Y (5%) | 1000 | model | 100.00% | 0.943 [0.932, 0.953] | 0.943 [0.932, 0.953] | 0.943 / 0.943 | 0.043 | 0.014 | 0.0164 |
| Gaussian M, binary Y (50%) | 50 | parametric | 100.00% | 0.935 [0.923, 0.945] | 0.935 [0.923, 0.945] | 0.935 / 0.935 | 0.058 | 0.007 | 0.1894 |
| Gaussian M, binary Y (50%) | 50 | nonparametric | 92.35% | 0.947 [0.936, 0.957] | 0.875 [0.859, 0.889] | 0.946 / 0.874 | 0.042 | 0.011 | 0.2106 |
| Gaussian M, binary Y (50%) | 50 | model | 95.10% | 0.951 [0.940, 0.960] | 0.904 [0.890, 0.917] | 0.950 / 0.903 | 0.037 | 0.012 | 0.2066 |
| Gaussian M, binary Y (50%) | 250 | parametric | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.039 | 0.015 | 0.0763 |
| Gaussian M, binary Y (50%) | 250 | nonparametric | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.034 | 0.020 | 0.0781 |
| Gaussian M, binary Y (50%) | 250 | model | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.035 | 0.019 | 0.0778 |
| Gaussian M, binary Y (50%) | 1000 | parametric | 100.00% | 0.944 [0.933, 0.954] | 0.944 [0.933, 0.954] | 0.944 / 0.944 | 0.035 | 0.021 | 0.0374 |
| Gaussian M, binary Y (50%) | 1000 | nonparametric | 100.00% | 0.944 [0.933, 0.954] | 0.944 [0.933, 0.954] | 0.944 / 0.944 | 0.034 | 0.022 | 0.0377 |
| Gaussian M, binary Y (50%) | 1000 | model | 100.00% | 0.943 [0.931, 0.952] | 0.943 [0.931, 0.952] | 0.943 / 0.943 | 0.034 | 0.024 | 0.0375 |
| binary M, Gaussian Y | 50 | parametric | 100.00% | 0.988 [0.982, 0.992] | 0.988 [0.982, 0.992] | 0.988 / 0.988 | 0.007 | 0.005 | 0.3600 |
| binary M, Gaussian Y | 50 | nonparametric | 91.60% | 0.988 [0.982, 0.992] | 0.905 [0.891, 0.917] | 0.988 / 0.905 | 0.007 | 0.005 | 0.3797 |
| binary M, Gaussian Y | 50 | model | 94.05% | 0.989 [0.983, 0.993] | 0.930 [0.918, 0.941] | 0.989 / 0.930 | 0.006 | 0.005 | 0.3846 |
| binary M, Gaussian Y | 250 | parametric | 100.00% | 0.949 [0.938, 0.958] | 0.949 [0.938, 0.958] | 0.949 / 0.949 | 0.037 | 0.013 | 0.1235 |
| binary M, Gaussian Y | 250 | nonparametric | 100.00% | 0.950 [0.939, 0.959] | 0.950 [0.939, 0.959] | 0.950 / 0.950 | 0.037 | 0.013 | 0.1253 |
| binary M, Gaussian Y | 250 | model | 100.00% | 0.952 [0.941, 0.960] | 0.952 [0.941, 0.960] | 0.952 / 0.952 | 0.035 | 0.013 | 0.1253 |
| binary M, Gaussian Y | 1000 | parametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.031 | 0.021 | 0.0584 |
| binary M, Gaussian Y | 1000 | nonparametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.029 | 0.023 | 0.0585 |
| binary M, Gaussian Y | 1000 | model | 100.00% | 0.945 [0.934, 0.954] | 0.945 [0.934, 0.954] | 0.945 / 0.945 | 0.032 | 0.024 | 0.0585 |
| binary M, binary Y (50%) | 50 | parametric | 99.95% | 0.997 [0.994, 0.999] | 0.997 [0.993, 0.999] | 0.997 / 0.997 | 0.000 | 0.003 | 0.1396 |
| binary M, binary Y (50%) | 50 | nonparametric | 78.30% | 1.000 [0.998, 1.000] | 0.783 [0.764, 0.801] | 1.000 / 0.783 | 0.000 | 0.000 | 0.1577 |
| binary M, binary Y (50%) | 50 | model | 84.70% | 0.999 [0.997, 1.000] | 0.847 [0.830, 0.862] | 0.999 / 0.847 | 0.000 | 0.001 | 0.1556 |
| binary M, binary Y (50%) | 250 | parametric | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.044 | 0.011 | 0.0441 |
| binary M, binary Y (50%) | 250 | nonparametric | 100.00% | 0.943 [0.932, 0.953] | 0.943 [0.932, 0.953] | 0.943 / 0.943 | 0.043 | 0.013 | 0.0459 |
| binary M, binary Y (50%) | 250 | model | 100.00% | 0.944 [0.933, 0.954] | 0.944 [0.933, 0.954] | 0.945 / 0.945 | 0.043 | 0.013 | 0.0456 |
| binary M, binary Y (50%) | 1000 | parametric | 100.00% | 0.954 [0.943, 0.962] | 0.954 [0.943, 0.962] | 0.954 / 0.954 | 0.035 | 0.011 | 0.0197 |
| binary M, binary Y (50%) | 1000 | nonparametric | 100.00% | 0.954 [0.943, 0.962] | 0.954 [0.943, 0.962] | 0.954 / 0.954 | 0.033 | 0.013 | 0.0199 |
| binary M, binary Y (50%) | 1000 | model | 100.00% | 0.953 [0.942, 0.961] | 0.953 [0.942, 0.961] | 0.953 / 0.953 | 0.034 | 0.014 | 0.0199 |
| Gaussian M, binary Y (50%), a = 0 | 250 | parametric | 100.00% | 0.963 [0.953, 0.970] | 0.963 [0.953, 0.970] | 0.963 / 0.963 | 0.019 | 0.018 | 0.0515 |
| Gaussian M, binary Y (50%), a = 0 | 250 | nonparametric | 100.00% | 0.960 [0.950, 0.968] | 0.960 [0.950, 0.968] | 0.960 / 0.960 | 0.021 | 0.020 | 0.0524 |
| Gaussian M, binary Y (50%), a = 0 | 250 | model | 100.00% | 0.962 [0.952, 0.969] | 0.962 [0.952, 0.969] | 0.962 / 0.962 | 0.021 | 0.017 | 0.0525 |
| Gaussian M, binary Y (50%), a = 0 | 1000 | parametric | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.031 | 0.023 | 0.0240 |
| Gaussian M, binary Y (50%), a = 0 | 1000 | nonparametric | 100.00% | 0.943 [0.932, 0.953] | 0.943 [0.932, 0.953] | 0.943 / 0.943 | 0.031 | 0.026 | 0.0241 |
| Gaussian M, binary Y (50%), a = 0 | 1000 | model | 100.00% | 0.944 [0.933, 0.954] | 0.944 [0.933, 0.954] | 0.944 / 0.944 | 0.032 | 0.024 | 0.0241 |
| binary M, Gaussian Y, a = 0 | 250 | parametric | 100.00% | 0.956 [0.946, 0.964] | 0.956 [0.946, 0.964] | 0.956 / 0.956 | 0.021 | 0.024 | 0.1102 |
| binary M, Gaussian Y, a = 0 | 250 | nonparametric | 100.00% | 0.956 [0.946, 0.965] | 0.956 [0.946, 0.965] | 0.956 / 0.956 | 0.020 | 0.024 | 0.1120 |
| binary M, Gaussian Y, a = 0 | 250 | model | 100.00% | 0.954 [0.944, 0.963] | 0.954 [0.944, 0.963] | 0.954 / 0.954 | 0.019 | 0.026 | 0.1119 |
| binary M, Gaussian Y, a = 0 | 1000 | parametric | 100.00% | 0.954 [0.944, 0.963] | 0.954 [0.944, 0.963] | 0.954 / 0.954 | 0.021 | 0.025 | 0.0505 |
| binary M, Gaussian Y, a = 0 | 1000 | nonparametric | 100.00% | 0.954 [0.943, 0.962] | 0.954 [0.943, 0.962] | 0.954 / 0.954 | 0.022 | 0.025 | 0.0508 |
| binary M, Gaussian Y, a = 0 | 1000 | model | 100.00% | 0.951 [0.941, 0.960] | 0.951 [0.941, 0.960] | 0.951 / 0.951 | 0.022 | 0.026 | 0.0507 |

### P_med

| Design | N | Method | Complete | Coverage, complete intervals | Coverage, all datasets | Same, population value | Too low | Too high | Mean width |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Gaussian M, Gaussian Y | 50 | parametric | 100.00% | 0.949 [0.938, 0.958] | 0.949 [0.938, 0.958] | 0.949 / 0.949 | 0.042 | 0.009 | 0.1425 |
| Gaussian M, Gaussian Y | 50 | nonparametric | 100.00% | 0.944 [0.932, 0.953] | 0.944 [0.932, 0.953] | 0.944 / 0.944 | 0.042 | 0.015 | 0.1503 |
| Gaussian M, Gaussian Y | 50 | model | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.045 | 0.009 | 0.1457 |
| Gaussian M, Gaussian Y | 50 | MBCO | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.034 | 0.019 | 0.1479 |
| Gaussian M, Gaussian Y | 250 | parametric | 100.00% | 0.956 [0.946, 0.965] | 0.956 [0.946, 0.965] | 0.956 / 0.956 | 0.028 | 0.016 | 0.0620 |
| Gaussian M, Gaussian Y | 250 | nonparametric | 100.00% | 0.960 [0.950, 0.968] | 0.960 [0.950, 0.968] | 0.960 / 0.960 | 0.026 | 0.015 | 0.0630 |
| Gaussian M, Gaussian Y | 250 | model | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.035 | 0.019 | 0.0596 |
| Gaussian M, Gaussian Y | 250 | MBCO | 100.00% | 0.951 [0.941, 0.960] | 0.951 [0.941, 0.960] | 0.951 / 0.951 | 0.028 | 0.021 | 0.0598 |
| Gaussian M, Gaussian Y | 1000 | parametric | 100.00% | 0.969 [0.960, 0.976] | 0.969 [0.960, 0.976] | 0.969 / 0.969 | 0.018 | 0.013 | 0.0350 |
| Gaussian M, Gaussian Y | 1000 | nonparametric | 100.00% | 0.972 [0.964, 0.979] | 0.972 [0.964, 0.979] | 0.972 / 0.972 | 0.015 | 0.013 | 0.0353 |
| Gaussian M, Gaussian Y | 1000 | model | 100.00% | 0.934 [0.923, 0.945] | 0.934 [0.923, 0.945] | 0.934 / 0.934 | 0.038 | 0.027 | 0.0295 |
| Gaussian M, Gaussian Y | 1000 | MBCO | 100.00% | 0.939 [0.927, 0.949] | 0.939 [0.927, 0.949] | 0.939 / 0.939 | 0.034 | 0.028 | 0.0295 |
| Gaussian M, binary Y (5%) | 50 | parametric | 36.15% | 0.999 [0.992, 1.000] | 0.361 [0.340, 0.382] | 0.999 / 0.361 | 0.000 | 0.001 | 0.0765 |
| Gaussian M, binary Y (5%) | 50 | nonparametric | 0.00% | none | 0.000 [0.000, 0.002] | none / 0.000 | none | none | none |
| Gaussian M, binary Y (5%) | 50 | model | 0.00% | none | 0.000 [0.000, 0.002] | none / 0.000 | none | none | none |
| Gaussian M, binary Y (5%) | 250 | parametric | 97.80% | 0.961 [0.951, 0.969] | 0.940 [0.928, 0.950] | 0.960 / 0.939 | 0.023 | 0.016 | 0.0217 |
| Gaussian M, binary Y (5%) | 250 | nonparametric | 24.75% | 0.966 [0.946, 0.980] | 0.239 [0.220, 0.258] | 0.966 / 0.239 | 0.022 | 0.012 | 0.0200 |
| Gaussian M, binary Y (5%) | 250 | model | 25.40% | 0.955 [0.933, 0.971] | 0.242 [0.224, 0.262] | 0.957 / 0.243 | 0.022 | 0.024 | 0.0194 |
| Gaussian M, binary Y (5%) | 1000 | parametric | 100.00% | 0.988 [0.982, 0.992] | 0.988 [0.982, 0.992] | 0.988 / 0.988 | 0.009 | 0.004 | 0.0107 |
| Gaussian M, binary Y (5%) | 1000 | nonparametric | 100.00% | 0.987 [0.980, 0.991] | 0.987 [0.980, 0.991] | 0.987 / 0.987 | 0.013 | 0.001 | 0.0103 |
| Gaussian M, binary Y (5%) | 1000 | model | 100.00% | 0.943 [0.931, 0.952] | 0.943 [0.931, 0.952] | 0.942 / 0.942 | 0.043 | 0.015 | 0.0085 |
| Gaussian M, binary Y (50%) | 50 | parametric | 100.00% | 0.939 [0.928, 0.949] | 0.939 [0.928, 0.949] | 0.939 / 0.939 | 0.054 | 0.007 | 0.0956 |
| Gaussian M, binary Y (50%) | 50 | nonparametric | 92.35% | 0.951 [0.940, 0.961] | 0.878 [0.863, 0.893] | 0.951 / 0.878 | 0.038 | 0.011 | 0.1061 |
| Gaussian M, binary Y (50%) | 50 | model | 95.10% | 0.951 [0.940, 0.960] | 0.904 [0.891, 0.917] | 0.951 / 0.904 | 0.037 | 0.012 | 0.1036 |
| Gaussian M, binary Y (50%) | 250 | parametric | 100.00% | 0.957 [0.947, 0.965] | 0.957 [0.947, 0.965] | 0.957 / 0.957 | 0.031 | 0.012 | 0.0406 |
| Gaussian M, binary Y (50%) | 250 | nonparametric | 100.00% | 0.960 [0.950, 0.968] | 0.960 [0.950, 0.968] | 0.960 / 0.960 | 0.026 | 0.015 | 0.0415 |
| Gaussian M, binary Y (50%) | 250 | model | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.032 | 0.021 | 0.0392 |
| Gaussian M, binary Y (50%) | 1000 | parametric | 100.00% | 0.986 [0.979, 0.990] | 0.986 [0.979, 0.990] | 0.986 / 0.986 | 0.007 | 0.007 | 0.0232 |
| Gaussian M, binary Y (50%) | 1000 | nonparametric | 100.00% | 0.986 [0.979, 0.990] | 0.986 [0.979, 0.990] | 0.986 / 0.986 | 0.007 | 0.007 | 0.0233 |
| Gaussian M, binary Y (50%) | 1000 | model | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.032 | 0.023 | 0.0191 |
| binary M, Gaussian Y | 50 | parametric | 100.00% | 0.990 [0.984, 0.993] | 0.990 [0.984, 0.993] | 0.990 / 0.990 | 0.005 | 0.005 | 0.0975 |
| binary M, Gaussian Y | 50 | nonparametric | 91.60% | 0.991 [0.985, 0.995] | 0.907 [0.894, 0.920] | 0.991 / 0.907 | 0.004 | 0.005 | 0.1090 |
| binary M, Gaussian Y | 50 | model | 94.05% | 0.990 [0.984, 0.994] | 0.931 [0.919, 0.942] | 0.990 / 0.931 | 0.005 | 0.005 | 0.1042 |
| binary M, Gaussian Y | 250 | parametric | 100.00% | 0.980 [0.972, 0.985] | 0.980 [0.972, 0.985] | 0.980 / 0.980 | 0.013 | 0.007 | 0.0394 |
| binary M, Gaussian Y | 250 | nonparametric | 100.00% | 0.979 [0.972, 0.985] | 0.979 [0.972, 0.985] | 0.979 / 0.979 | 0.015 | 0.006 | 0.0403 |
| binary M, Gaussian Y | 250 | model | 100.00% | 0.952 [0.942, 0.961] | 0.952 [0.942, 0.961] | 0.952 / 0.952 | 0.035 | 0.013 | 0.0349 |
| binary M, Gaussian Y | 1000 | parametric | 100.00% | 0.998 [0.995, 0.999] | 0.998 [0.995, 0.999] | 0.998 / 0.998 | 0.000 | 0.002 | 0.0254 |
| binary M, Gaussian Y | 1000 | nonparametric | 100.00% | 0.999 [0.996, 1.000] | 0.999 [0.996, 1.000] | 0.999 / 0.999 | 0.000 | 0.002 | 0.0255 |
| binary M, Gaussian Y | 1000 | model | 100.00% | 0.942 [0.930, 0.951] | 0.942 [0.930, 0.951] | 0.942 / 0.942 | 0.033 | 0.025 | 0.0164 |
| binary M, binary Y (50%) | 50 | parametric | 99.95% | 0.997 [0.993, 0.999] | 0.997 [0.993, 0.999] | 0.997 / 0.997 | 0.001 | 0.003 | 0.0707 |
| binary M, binary Y (50%) | 50 | nonparametric | 78.30% | 1.000 [0.998, 1.000] | 0.783 [0.764, 0.801] | 1.000 / 0.783 | 0.000 | 0.000 | 0.0797 |
| binary M, binary Y (50%) | 50 | model | 84.70% | 0.999 [0.997, 1.000] | 0.847 [0.830, 0.862] | 0.999 / 0.847 | 0.001 | 0.000 | 0.0780 |
| binary M, binary Y (50%) | 250 | parametric | 100.00% | 0.991 [0.985, 0.994] | 0.991 [0.985, 0.994] | 0.991 / 0.991 | 0.003 | 0.006 | 0.0260 |
| binary M, binary Y (50%) | 250 | nonparametric | 100.00% | 0.990 [0.984, 0.993] | 0.990 [0.984, 0.993] | 0.990 / 0.990 | 0.003 | 0.007 | 0.0267 |
| binary M, binary Y (50%) | 250 | model | 100.00% | 0.949 [0.938, 0.958] | 0.949 [0.938, 0.958] | 0.948 / 0.948 | 0.036 | 0.015 | 0.0234 |
| binary M, binary Y (50%) | 1000 | parametric | 100.00% | 0.998 [0.995, 0.999] | 0.998 [0.995, 0.999] | 0.998 / 0.998 | 0.000 | 0.002 | 0.0168 |
| binary M, binary Y (50%) | 1000 | nonparametric | 100.00% | 0.999 [0.996, 1.000] | 0.999 [0.996, 1.000] | 0.999 / 0.999 | 0.000 | 0.002 | 0.0169 |
| binary M, binary Y (50%) | 1000 | model | 100.00% | 0.956 [0.946, 0.964] | 0.956 [0.946, 0.964] | 0.955 / 0.955 | 0.030 | 0.015 | 0.0106 |
| Gaussian M, binary Y (50%), a = 0 | 250 | parametric | 100.00% | 0.986 [0.979, 0.990] | 0.986 [0.979, 0.990] | 0.986 / 0.986 | 0.007 | 0.007 | 0.0291 |
| Gaussian M, binary Y (50%), a = 0 | 250 | nonparametric | 100.00% | 0.985 [0.979, 0.990] | 0.985 [0.979, 0.990] | 0.985 / 0.985 | 0.009 | 0.006 | 0.0295 |
| Gaussian M, binary Y (50%), a = 0 | 250 | model | 100.00% | 0.966 [0.957, 0.973] | 0.966 [0.957, 0.973] | 0.966 / 0.966 | 0.019 | 0.015 | 0.0267 |
| Gaussian M, binary Y (50%), a = 0 | 1000 | parametric | 100.00% | 0.996 [0.992, 0.998] | 0.996 [0.992, 0.998] | 0.996 / 0.996 | 0.003 | 0.001 | 0.0181 |
| Gaussian M, binary Y (50%), a = 0 | 1000 | nonparametric | 100.00% | 0.997 [0.993, 0.999] | 0.997 [0.993, 0.999] | 0.997 / 0.997 | 0.002 | 0.002 | 0.0182 |
| Gaussian M, binary Y (50%), a = 0 | 1000 | model | 100.00% | 0.949 [0.938, 0.958] | 0.949 [0.938, 0.958] | 0.949 / 0.949 | 0.028 | 0.023 | 0.0125 |
| binary M, Gaussian Y, a = 0 | 250 | parametric | 100.00% | 0.991 [0.986, 0.995] | 0.991 [0.986, 0.995] | 0.991 / 0.991 | 0.004 | 0.004 | 0.0361 |
| binary M, Gaussian Y, a = 0 | 250 | nonparametric | 100.00% | 0.987 [0.981, 0.991] | 0.987 [0.981, 0.991] | 0.987 / 0.987 | 0.007 | 0.005 | 0.0368 |
| binary M, Gaussian Y, a = 0 | 250 | model | 100.00% | 0.959 [0.949, 0.967] | 0.959 [0.949, 0.967] | 0.959 / 0.959 | 0.017 | 0.025 | 0.0313 |
| binary M, Gaussian Y, a = 0 | 1000 | parametric | 100.00% | 0.999 [0.996, 1.000] | 0.999 [0.996, 1.000] | 0.999 / 0.999 | 0.001 | 0.001 | 0.0241 |
| binary M, Gaussian Y, a = 0 | 1000 | nonparametric | 100.00% | 0.999 [0.996, 1.000] | 0.999 [0.996, 1.000] | 0.999 / 0.999 | 0.001 | 0.001 | 0.0241 |
| binary M, Gaussian Y, a = 0 | 1000 | model | 100.00% | 0.952 [0.942, 0.961] | 0.952 [0.942, 0.961] | 0.952 / 0.952 | 0.023 | 0.025 | 0.0145 |
