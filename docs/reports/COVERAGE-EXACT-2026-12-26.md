# Coverage of the exact P_med intervals, 2026-12-26

Since #190, `pmed()` computes P_med from a formula instead of simulating it. How often do its 95% intervals now contain the true value? The study was run once, for release 0.9.0.
There is no pass or fail: every cell is reported, and readers decide what is good enough for their use. It continues the [first study](COVERAGE-NIE-2026-12-26.md) ("S1"), partly on the same datasets.

## What it shows

1. **The excess width is gone.** At N = 1000 the simulated intervals of the parametric (default) and nonparametric bootstraps covered .969 to .999. On the same datasets the exact ones cover .933 to .954 and are .58 to .83 times as wide.
2. **At N = 250 or 1000, coverage is .933 to .959** in 33 of the 36 cells. The other three are one design (binary mediator, b = 0, N = 250), where the intervals are too wide: .980 to .981.
3. **The weakest cell is the default method with a Gaussian mediator at N = 1000: .933 [.922, .944].** The other two bootstraps give .940 there. See "The low cells" below: chance may explain most of it, but this study cannot rule out a small shortfall.
4. **With no effect, the intervals exclude .5 about as often as they should.** At N = 1000 they do so in 4.1% to 5.2% of the datasets; the target is 5%. Simulated intervals of the parametric and nonparametric bootstraps did so in 0.1% to 0.2%
   (binary mediator, a = 0). At N = 250 it is 4.35% to 5.95%, apart from the design of point 2 (1.9% to 2.1%).
5. **Real effects are found more often, so conclusions can change.** With a binary mediator and an effect, the parametric interval excludes .5 in 98% of the datasets instead of 60% at N = 1000, and in 43% instead of 21% at N = 250.
6. **The model bootstrap hardly changes.** Its coverage differs from S1 by .006 or less, within bootstrap error. It shared one set of simulated pairs among its draws, so the noise did not widen its intervals.
7. **N = 50 depends on the design.** With a binary mediator the intervals are too wide (.989 to .990), and the nonparametric and model bootstraps give none for 8% and 5% of the datasets. With a Gaussian mediator coverage is .939 to .945.
8. **Misses are lopsided when there is an effect.** In all 12 cells with an effect and N of 250 or more, the interval lies below the true value more often than above it.

### The low cells

In four of the 42 cells the whole 95% range is below .95. With 42 cells, about one would be expected by chance.

| Design | N | Method | Coverage |
| --- | --- | --- | --- |
| Gaussian M | 50 | nonparametric | .939 [.928, .949] |
| Gaussian M | 1000 | parametric (the default) | .933 [.922, .944] |
| Gaussian M | 1000 | nonparametric | .940 [.928, .950] |
| Gaussian M | 1000 | model | .940 [.928, .950] |

The three cells at N = 1000 are one piece of evidence, not three: they share their datasets, and 109 datasets are missed by all three (the parametric bootstrap misses 133, the others 121 each). They are also the datasets on which S1 found .939 to .945 for the NIE,
and .934 (model bootstrap) and .939 (MBCO) for P_med, so S1 is not separate evidence.

* The intervals have the width that theory asks for: mean width / 3.92 is .0074 to .0075, and the standard error of the estimate is .0075.
* The estimates of these 2,000 datasets vary about 3% more than that (standard deviation .0078, about 2 standard errors too much). That fits chance in the datasets, but does not prove it.
* The other two Gaussian designs at N = 1000, which have new datasets but no effect (a = 0 or b = 0), give .948 to .956.
* The parametric bootstrap keeps the residual SDs fixed, so its intervals are about 1% narrower than those of the other two. That is a real but small part of its .933.

Only new datasets could settle it.

### Why the old intervals were too wide

For 20 datasets of two designs at N = 1000, the same bootstrap draws were evaluated both ways. Simulation added noise with a standard deviation of .005 to every draw. The real spread of the draws is .0077 with a Gaussian mediator and .0041 with a
binary one, so the noise alone made the intervals 1.20 and 1.56 to 1.59 times as wide.

### Binary outcomes

They were not run again. For a binary outcome the exact P_med interval is `(NIE limits + 1) / 2`, so S1's NIE coverage is its **implied** coverage. This was checked on 20 datasets of each of the three designs with a binary outcome, at N = 250 and 1000:

* Parametric bootstrap: the P_med limits equal (S1's NIE limits + 1) / 2 to 1e-15 in all 120 datasets.
* Nonparametric and model bootstraps: within the new runs the two intervals agree to 1e-15, and are missing for the same datasets, in all 240 runs. Their resamples differ from S1's, so "implied" rests here on the same method and the same rules for valid draws.

## What was run

| | |
|---|---|
| Datasets | 2,000 in each of 42 cells; nominal level 95%; standard error of a coverage about .005 |
| Designs | a Gaussian or binary mediator with a Gaussian outcome, one binary covariate, a binary treatment. X and C are 1 with probability .5; M = aX + 0.4C + noise, or logit P(M = 1) = -0.25 + aX + 0.4C; Y = 0.3X + bM + 0.4C + noise; both noise SDs are 1. Effect: a = 0.5, b = 0.4, N = 50, 250, 1000. No effect: a = 0 with b = 0.4, and b = 0 with a = 0.5, N = 250, 1000 |
| Shared with S1 | the datasets of 24 cells (both designs with an effect; binary mediator with a = 0). The other 18 cells are new |
| Methods | the parametric, nonparametric and model bootstraps, `n_boot` = 1000, `evaluator = "exact"` |
| True P_med | .5522335 (Gaussian mediator) and .5135812 (binary mediator, population) with an effect, .5 without; from the generating values, without the package |
| Package | probmed 0.8.0.9000 at `15e1bd69` (`dev`) |
| Versions | R 4.4.0, medfit 0.21.3, S7 1.0.1, lpSolve 5.6.23, MASS 7.3-66, as in S1 |
| Computer | Hopper, jobs 4388022 (pilot, part of the run) and 4388041: 442 tasks, all completed, 42 core-hours |
| Files | `scripts/coverage-exact/`: settings fixed before the run (`manifest.dcf`), code, and every number (`results/`; `coverage-exact-tasks.csv` has the job, host and random-number block of every task). The results for each dataset are on Hopper in `~/probmed-exact-090/coverage-exact/parts` |

**Control.** With the parametric bootstrap, the limits of the product of paths and of the NIE must equal S1's for the same dataset. They do, with no difference at all, in all 16,000 datasets of the main cells and all 120 of the binary-outcome check.

No run stopped and none had an error. In 276 of the 84,000 runs, all with a binary mediator at N = 50, fewer than 99% of the refits were usable, so no interval was given.

## How to read the tables

* **Complete:** the share of datasets with an interval that is finite, ordered, and marked "ok" by the methods that have a status.
* **Coverage, complete intervals:** what a user sees who got an interval. **All datasets** counts a missing interval as a miss. Brackets are exact 95% ranges.
* The truth is the value for the observed covariate rows. The next column gives both coverages for the population value instead; they differ by at most .0005.
* **Too low, too high:** how often a complete interval lies entirely below or above the truth.
* **Excludes no effect:** how often a complete interval excludes .5 (P_med) or 0 (NIE). In the rows with a = 0 or b = 0 this is the error rate, with a target of .05.

## Limits

* No cell has both paths equal to 0 (#47), and b = 0 was not studied with a binary outcome.
* One mediator, a binary treatment, correctly specified models. Nothing here covers `"mbco"`, several mediators, an `X:M` interaction or lavaan models.
* The parametric bootstrap's normal draws depend on the linear algebra library, so its numbers will not repeat digit for digit on a Mac.

## Every cell

### P_med

| Design | N | Method | Complete | Coverage, complete intervals | Coverage, all datasets | Same, population value | Too low | Too high | Excludes no effect | Mean width | Median width |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Gaussian M | 50 | parametric | 100.00% | 0.943 [0.931, 0.952] | 0.943 [0.931, 0.952] | 0.943 / 0.943 | 0.046 | 0.011 | 0.283 | 0.1411 | 0.1422 |
| Gaussian M | 50 | nonparametric | 100.00% | 0.939 [0.928, 0.949] | 0.939 [0.928, 0.949] | 0.939 / 0.939 | 0.044 | 0.017 | 0.285 | 0.1491 | 0.1501 |
| Gaussian M | 50 | model | 100.00% | 0.945 [0.934, 0.955] | 0.945 [0.934, 0.955] | 0.945 / 0.945 | 0.044 | 0.011 | 0.270 | 0.1454 | 0.1472 |
| Gaussian M | 250 | parametric | 100.00% | 0.944 [0.933, 0.954] | 0.944 [0.933, 0.954] | 0.944 / 0.944 | 0.038 | 0.018 | 0.974 | 0.0587 | 0.0588 |
| Gaussian M | 250 | nonparametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.030 | 0.021 | 0.973 | 0.0597 | 0.0597 |
| Gaussian M | 250 | model | 100.00% | 0.943 [0.932, 0.953] | 0.943 [0.932, 0.953] | 0.943 / 0.943 | 0.038 | 0.018 | 0.973 | 0.0595 | 0.0597 |
| Gaussian M | 1000 | parametric | 100.00% | 0.933 [0.922, 0.944] | 0.933 [0.922, 0.944] | 0.933 / 0.933 | 0.040 | 0.027 | 1.000 | 0.0291 | 0.0291 |
| Gaussian M | 1000 | nonparametric | 100.00% | 0.940 [0.928, 0.950] | 0.940 [0.928, 0.950] | 0.940 / 0.940 | 0.034 | 0.026 | 1.000 | 0.0294 | 0.0294 |
| Gaussian M | 1000 | model | 100.00% | 0.940 [0.928, 0.950] | 0.940 [0.928, 0.950] | 0.940 / 0.940 | 0.035 | 0.025 | 1.000 | 0.0294 | 0.0293 |
| binary M | 50 | parametric | 100.00% | 0.989 [0.983, 0.993] | 0.989 [0.983, 0.993] | 0.989 / 0.989 | 0.006 | 0.005 | 0.026 | 0.0957 | 0.0931 |
| binary M | 50 | nonparametric | 91.65% | 0.990 [0.984, 0.994] | 0.907 [0.893, 0.919] | 0.990 / 0.907 | 0.004 | 0.006 | 0.019 | 0.1074 | 0.1057 |
| binary M | 50 | model | 94.55% | 0.989 [0.984, 0.994] | 0.935 [0.924, 0.946] | 0.989 / 0.935 | 0.004 | 0.006 | 0.026 | 0.1042 | 0.1017 |
| binary M | 250 | parametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.038 | 0.014 | 0.431 | 0.0339 | 0.0341 |
| binary M | 250 | nonparametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.037 | 0.015 | 0.437 | 0.0349 | 0.0349 |
| binary M | 250 | model | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.036 | 0.015 | 0.432 | 0.0346 | 0.0347 |
| binary M | 1000 | parametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.032 | 0.021 | 0.978 | 0.0161 | 0.0161 |
| binary M | 1000 | nonparametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.029 | 0.023 | 0.976 | 0.0162 | 0.0162 |
| binary M | 1000 | model | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.029 | 0.024 | 0.975 | 0.0162 | 0.0162 |
| Gaussian M, b = 0 | 250 | parametric | 100.00% | 0.943 [0.931, 0.952] | 0.943 [0.931, 0.952] | 0.943 / 0.943 | 0.033 | 0.025 | 0.058 | 0.0377 | 0.0375 |
| Gaussian M, b = 0 | 250 | nonparametric | 100.00% | 0.941 [0.929, 0.950] | 0.941 [0.929, 0.950] | 0.941 / 0.941 | 0.033 | 0.027 | 0.059 | 0.0382 | 0.0378 |
| Gaussian M, b = 0 | 250 | model | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.029 | 0.025 | 0.054 | 0.0381 | 0.0379 |
| Gaussian M, b = 0 | 1000 | parametric | 100.00% | 0.956 [0.946, 0.965] | 0.956 [0.946, 0.965] | 0.956 / 0.956 | 0.023 | 0.021 | 0.044 | 0.0179 | 0.0178 |
| Gaussian M, b = 0 | 1000 | nonparametric | 100.00% | 0.955 [0.944, 0.963] | 0.955 [0.944, 0.963] | 0.955 / 0.955 | 0.025 | 0.021 | 0.045 | 0.0180 | 0.0180 |
| Gaussian M, b = 0 | 1000 | model | 100.00% | 0.951 [0.940, 0.960] | 0.951 [0.940, 0.960] | 0.951 / 0.951 | 0.025 | 0.024 | 0.050 | 0.0180 | 0.0179 |
| binary M, b = 0 | 250 | parametric | 100.00% | 0.981 [0.974, 0.987] | 0.981 [0.974, 0.987] | 0.981 / 0.981 | 0.009 | 0.010 | 0.019 | 0.0223 | 0.0218 |
| binary M, b = 0 | 250 | nonparametric | 100.00% | 0.981 [0.973, 0.986] | 0.981 [0.973, 0.986] | 0.981 / 0.981 | 0.009 | 0.011 | 0.019 | 0.0230 | 0.0224 |
| binary M, b = 0 | 250 | model | 100.00% | 0.980 [0.972, 0.985] | 0.980 [0.972, 0.985] | 0.980 / 0.980 | 0.011 | 0.010 | 0.021 | 0.0230 | 0.0226 |
| binary M, b = 0 | 1000 | parametric | 100.00% | 0.959 [0.949, 0.967] | 0.959 [0.949, 0.967] | 0.959 / 0.959 | 0.021 | 0.020 | 0.041 | 0.0093 | 0.0093 |
| binary M, b = 0 | 1000 | nonparametric | 100.00% | 0.955 [0.944, 0.963] | 0.955 [0.944, 0.963] | 0.955 / 0.955 | 0.024 | 0.021 | 0.045 | 0.0094 | 0.0093 |
| binary M, b = 0 | 1000 | model | 100.00% | 0.957 [0.947, 0.965] | 0.957 [0.947, 0.965] | 0.957 / 0.957 | 0.022 | 0.021 | 0.043 | 0.0094 | 0.0094 |
| Gaussian M, a = 0 | 250 | parametric | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.029 | 0.025 | 0.053 | 0.0527 | 0.0529 |
| Gaussian M, a = 0 | 250 | nonparametric | 100.00% | 0.950 [0.939, 0.959] | 0.950 [0.939, 0.959] | 0.950 / 0.950 | 0.028 | 0.022 | 0.051 | 0.0532 | 0.0532 |
| Gaussian M, a = 0 | 250 | model | 100.00% | 0.951 [0.940, 0.960] | 0.951 [0.940, 0.960] | 0.951 / 0.951 | 0.028 | 0.022 | 0.050 | 0.0529 | 0.0529 |
| Gaussian M, a = 0 | 1000 | parametric | 100.00% | 0.950 [0.940, 0.959] | 0.950 [0.940, 0.959] | 0.950 / 0.950 | 0.026 | 0.024 | 0.050 | 0.0260 | 0.0260 |
| Gaussian M, a = 0 | 1000 | nonparametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.029 | 0.023 | 0.052 | 0.0261 | 0.0261 |
| Gaussian M, a = 0 | 1000 | model | 100.00% | 0.952 [0.941, 0.960] | 0.952 [0.941, 0.960] | 0.952 / 0.952 | 0.026 | 0.022 | 0.049 | 0.0260 | 0.0261 |
| binary M, a = 0 | 250 | parametric | 100.00% | 0.956 [0.946, 0.964] | 0.956 [0.946, 0.964] | 0.956 / 0.956 | 0.021 | 0.024 | 0.044 | 0.0303 | 0.0302 |
| binary M, a = 0 | 250 | nonparametric | 100.00% | 0.954 [0.944, 0.963] | 0.954 [0.944, 0.963] | 0.954 / 0.954 | 0.022 | 0.024 | 0.046 | 0.0312 | 0.0309 |
| binary M, a = 0 | 250 | model | 100.00% | 0.957 [0.947, 0.965] | 0.957 [0.947, 0.965] | 0.957 / 0.957 | 0.019 | 0.025 | 0.043 | 0.0309 | 0.0307 |
| binary M, a = 0 | 1000 | parametric | 100.00% | 0.954 [0.944, 0.963] | 0.954 [0.944, 0.963] | 0.954 / 0.954 | 0.021 | 0.025 | 0.046 | 0.0140 | 0.0140 |
| binary M, a = 0 | 1000 | nonparametric | 100.00% | 0.952 [0.941, 0.960] | 0.952 [0.941, 0.960] | 0.952 / 0.952 | 0.022 | 0.026 | 0.049 | 0.0141 | 0.0141 |
| binary M, a = 0 | 1000 | model | 100.00% | 0.952 [0.942, 0.961] | 0.952 [0.942, 0.961] | 0.952 / 0.952 | 0.022 | 0.026 | 0.048 | 0.0141 | 0.0140 |

### Natural indirect effect

| Design | N | Method | Complete | Coverage, complete intervals | Coverage, all datasets | Same, population value | Too low | Too high | Excludes no effect | Mean width | Median width |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Gaussian M | 50 | parametric | 100.00% | 0.944 [0.933, 0.954] | 0.944 [0.933, 0.954] | 0.944 / 0.944 | 0.047 | 0.009 | 0.283 | 0.5907 | 0.5851 |
| Gaussian M | 50 | nonparametric | 100.00% | 0.938 [0.926, 0.948] | 0.938 [0.926, 0.948] | 0.938 / 0.938 | 0.050 | 0.013 | 0.285 | 0.5856 | 0.5803 |
| Gaussian M | 50 | model | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.046 | 0.009 | 0.271 | 0.5945 | 0.5872 |
| Gaussian M | 250 | parametric | 100.00% | 0.945 [0.934, 0.955] | 0.945 [0.934, 0.955] | 0.945 / 0.945 | 0.036 | 0.018 | 0.974 | 0.2375 | 0.2362 |
| Gaussian M | 250 | nonparametric | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.034 | 0.019 | 0.973 | 0.2366 | 0.2350 |
| Gaussian M | 250 | model | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.037 | 0.017 | 0.973 | 0.2376 | 0.2372 |
| Gaussian M | 1000 | parametric | 100.00% | 0.939 [0.928, 0.949] | 0.939 [0.928, 0.949] | 0.939 / 0.939 | 0.035 | 0.025 | 1.000 | 0.1166 | 0.1165 |
| Gaussian M | 1000 | nonparametric | 100.00% | 0.939 [0.928, 0.949] | 0.939 [0.928, 0.949] | 0.939 / 0.939 | 0.035 | 0.025 | 1.000 | 0.1165 | 0.1164 |
| Gaussian M | 1000 | model | 100.00% | 0.940 [0.929, 0.950] | 0.940 [0.929, 0.950] | 0.940 / 0.940 | 0.035 | 0.025 | 1.000 | 0.1166 | 0.1163 |
| binary M | 50 | parametric | 100.00% | 0.988 [0.982, 0.992] | 0.988 [0.982, 0.992] | 0.988 / 0.988 | 0.007 | 0.005 | 0.026 | 0.3600 | 0.3503 |
| binary M | 50 | nonparametric | 91.65% | 0.989 [0.983, 0.993] | 0.906 [0.893, 0.919] | 0.989 / 0.906 | 0.005 | 0.006 | 0.019 | 0.3802 | 0.3700 |
| binary M | 50 | model | 94.55% | 0.989 [0.983, 0.993] | 0.935 [0.923, 0.945] | 0.989 / 0.935 | 0.005 | 0.006 | 0.026 | 0.3849 | 0.3751 |
| binary M | 250 | parametric | 100.00% | 0.949 [0.938, 0.958] | 0.949 [0.938, 0.958] | 0.949 / 0.949 | 0.037 | 0.013 | 0.431 | 0.1235 | 0.1227 |
| binary M | 250 | nonparametric | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.039 | 0.015 | 0.437 | 0.1253 | 0.1246 |
| binary M | 250 | model | 100.00% | 0.949 [0.938, 0.958] | 0.949 [0.938, 0.958] | 0.949 / 0.949 | 0.037 | 0.014 | 0.432 | 0.1254 | 0.1249 |
| binary M | 1000 | parametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.031 | 0.021 | 0.978 | 0.0584 | 0.0582 |
| binary M | 1000 | nonparametric | 100.00% | 0.950 [0.939, 0.959] | 0.950 [0.939, 0.959] | 0.950 / 0.950 | 0.029 | 0.022 | 0.976 | 0.0585 | 0.0584 |
| binary M | 1000 | model | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.029 | 0.025 | 0.975 | 0.0586 | 0.0584 |
| Gaussian M, b = 0 | 250 | parametric | 100.00% | 0.943 [0.931, 0.952] | 0.943 [0.931, 0.952] | 0.943 / 0.943 | 0.033 | 0.025 | 0.058 | 0.1355 | 0.1344 |
| Gaussian M, b = 0 | 250 | nonparametric | 100.00% | 0.941 [0.929, 0.950] | 0.941 [0.929, 0.950] | 0.941 / 0.941 | 0.033 | 0.027 | 0.059 | 0.1353 | 0.1334 |
| Gaussian M, b = 0 | 250 | model | 100.00% | 0.946 [0.935, 0.955] | 0.946 [0.935, 0.955] | 0.946 / 0.946 | 0.029 | 0.025 | 0.054 | 0.1362 | 0.1351 |
| Gaussian M, b = 0 | 1000 | parametric | 100.00% | 0.956 [0.946, 0.965] | 0.956 [0.946, 0.965] | 0.956 / 0.956 | 0.023 | 0.021 | 0.044 | 0.0636 | 0.0636 |
| Gaussian M, b = 0 | 1000 | nonparametric | 100.00% | 0.955 [0.944, 0.963] | 0.955 [0.944, 0.963] | 0.955 / 0.955 | 0.025 | 0.021 | 0.045 | 0.0637 | 0.0637 |
| Gaussian M, b = 0 | 1000 | model | 100.00% | 0.951 [0.940, 0.960] | 0.951 [0.940, 0.960] | 0.951 / 0.951 | 0.025 | 0.024 | 0.050 | 0.0638 | 0.0636 |
| binary M, b = 0 | 250 | parametric | 100.00% | 0.981 [0.974, 0.987] | 0.981 [0.974, 0.987] | 0.981 / 0.981 | 0.009 | 0.010 | 0.019 | 0.0797 | 0.0779 |
| binary M, b = 0 | 250 | nonparametric | 100.00% | 0.981 [0.973, 0.986] | 0.981 [0.973, 0.986] | 0.981 / 0.981 | 0.009 | 0.011 | 0.019 | 0.0811 | 0.0790 |
| binary M, b = 0 | 250 | model | 100.00% | 0.980 [0.972, 0.985] | 0.980 [0.972, 0.985] | 0.980 / 0.980 | 0.011 | 0.010 | 0.021 | 0.0817 | 0.0799 |
| binary M, b = 0 | 1000 | parametric | 100.00% | 0.959 [0.949, 0.967] | 0.959 [0.949, 0.967] | 0.959 / 0.959 | 0.021 | 0.020 | 0.041 | 0.0331 | 0.0331 |
| binary M, b = 0 | 1000 | nonparametric | 100.00% | 0.955 [0.944, 0.963] | 0.955 [0.944, 0.963] | 0.955 / 0.955 | 0.024 | 0.021 | 0.045 | 0.0333 | 0.0330 |
| binary M, b = 0 | 1000 | model | 100.00% | 0.957 [0.947, 0.965] | 0.957 [0.947, 0.965] | 0.957 / 0.957 | 0.022 | 0.021 | 0.043 | 0.0333 | 0.0332 |
| Gaussian M, a = 0 | 250 | parametric | 100.00% | 0.947 [0.936, 0.956] | 0.947 [0.936, 0.956] | 0.947 / 0.947 | 0.029 | 0.025 | 0.053 | 0.2046 | 0.2041 |
| Gaussian M, a = 0 | 250 | nonparametric | 100.00% | 0.950 [0.939, 0.959] | 0.950 [0.939, 0.959] | 0.950 / 0.950 | 0.028 | 0.022 | 0.051 | 0.2041 | 0.2033 |
| Gaussian M, a = 0 | 250 | model | 100.00% | 0.951 [0.940, 0.960] | 0.951 [0.940, 0.960] | 0.951 / 0.951 | 0.028 | 0.022 | 0.050 | 0.2046 | 0.2040 |
| Gaussian M, a = 0 | 1000 | parametric | 100.00% | 0.950 [0.940, 0.959] | 0.950 [0.940, 0.959] | 0.950 / 0.950 | 0.026 | 0.024 | 0.050 | 0.0997 | 0.0999 |
| Gaussian M, a = 0 | 1000 | nonparametric | 100.00% | 0.948 [0.937, 0.957] | 0.948 [0.937, 0.957] | 0.948 / 0.948 | 0.029 | 0.023 | 0.052 | 0.0997 | 0.0996 |
| Gaussian M, a = 0 | 1000 | model | 100.00% | 0.952 [0.941, 0.960] | 0.952 [0.941, 0.960] | 0.952 / 0.952 | 0.026 | 0.022 | 0.049 | 0.0997 | 0.0997 |
| binary M, a = 0 | 250 | parametric | 100.00% | 0.956 [0.946, 0.964] | 0.956 [0.946, 0.964] | 0.956 / 0.956 | 0.021 | 0.024 | 0.044 | 0.1102 | 0.1089 |
| binary M, a = 0 | 250 | nonparametric | 100.00% | 0.954 [0.944, 0.963] | 0.954 [0.944, 0.963] | 0.954 / 0.954 | 0.022 | 0.024 | 0.046 | 0.1119 | 0.1114 |
| binary M, a = 0 | 250 | model | 100.00% | 0.957 [0.947, 0.965] | 0.957 [0.947, 0.965] | 0.957 / 0.957 | 0.019 | 0.025 | 0.043 | 0.1117 | 0.1110 |
| binary M, a = 0 | 1000 | parametric | 100.00% | 0.954 [0.944, 0.963] | 0.954 [0.944, 0.963] | 0.954 / 0.954 | 0.021 | 0.025 | 0.046 | 0.0505 | 0.0503 |
| binary M, a = 0 | 1000 | nonparametric | 100.00% | 0.952 [0.941, 0.960] | 0.952 [0.941, 0.960] | 0.952 / 0.952 | 0.022 | 0.026 | 0.049 | 0.0507 | 0.0506 |
| binary M, a = 0 | 1000 | model | 100.00% | 0.952 [0.942, 0.961] | 0.952 [0.942, 0.961] | 0.952 / 0.952 | 0.022 | 0.026 | 0.048 | 0.0506 | 0.0505 |

### Simulated and exact P_med intervals of the same datasets

| Design | N | Method | Datasets | Only exact / only simulated | Simulated | Exact | Difference (SE) | Width, exact / simulated | Excludes .5, simulated | Excludes .5, exact |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Gaussian M | 50 | parametric | 2000 | 0 / 0 | 0.949 | 0.943 | -0.0060 (0.0020) | 0.99 | 0.271 | 0.283 |
| Gaussian M | 50 | nonparametric | 2000 | 0 / 0 | 0.944 | 0.939 | -0.0045 (0.0025) | 0.99 | 0.269 | 0.285 |
| Gaussian M | 50 | model | 2000 | 0 / 0 | 0.946 | 0.945 | -0.0005 (0.0023) | 1.00 | 0.276 | 0.270 |
| Gaussian M | 250 | parametric | 2000 | 0 / 0 | 0.956 | 0.944 | -0.0120 (0.0024) | 0.95 | 0.965 | 0.974 |
| Gaussian M | 250 | nonparametric | 2000 | 0 / 0 | 0.960 | 0.948 | -0.0115 (0.0028) | 0.95 | 0.965 | 0.973 |
| Gaussian M | 250 | model | 2000 | 0 / 0 | 0.946 | 0.943 | -0.0030 (0.0027) | 1.00 | 0.974 | 0.973 |
| Gaussian M | 1000 | parametric | 2000 | 0 / 0 | 0.969 | 0.933 | -0.0355 (0.0041) | 0.83 | 1.000 | 1.000 |
| Gaussian M | 1000 | nonparametric | 2000 | 0 / 0 | 0.972 | 0.940 | -0.0325 (0.0040) | 0.83 | 1.000 | 1.000 |
| Gaussian M | 1000 | model | 2000 | 0 / 0 | 0.934 | 0.940 | +0.0050 (0.0029) | 1.00 | 1.000 | 1.000 |
| binary M | 50 | parametric | 2000 | 0 / 0 | 0.990 | 0.989 | -0.0010 (0.0007) | 0.98 | 0.022 | 0.026 |
| binary M | 50 | nonparametric | 1812 | 21 / 20 | 0.992 | 0.991 | -0.0011 (0.0011) | 0.98 | 0.015 | 0.018 |
| binary M | 50 | model | 1860 | 31 / 21 | 0.990 | 0.991 | +0.0011 (0.0015) | 1.00 | 0.023 | 0.022 |
| binary M | 250 | parametric | 2000 | 0 / 0 | 0.980 | 0.948 | -0.0320 (0.0039) | 0.86 | 0.213 | 0.431 |
| binary M | 250 | nonparametric | 2000 | 0 / 0 | 0.979 | 0.948 | -0.0310 (0.0039) | 0.86 | 0.222 | 0.437 |
| binary M | 250 | model | 2000 | 0 / 0 | 0.952 | 0.948 | -0.0040 (0.0031) | 0.99 | 0.418 | 0.432 |
| binary M | 1000 | parametric | 2000 | 0 / 0 | 0.998 | 0.948 | -0.0505 (0.0049) | 0.64 | 0.597 | 0.978 |
| binary M | 1000 | nonparametric | 2000 | 0 / 0 | 0.999 | 0.948 | -0.0505 (0.0049) | 0.64 | 0.600 | 0.976 |
| binary M | 1000 | model | 2000 | 0 / 0 | 0.942 | 0.948 | +0.0060 (0.0041) | 0.99 | 0.966 | 0.975 |
| binary M, a = 0 | 250 | parametric | 2000 | 0 / 0 | 0.991 | 0.956 | -0.0355 (0.0041) | 0.84 | 0.009 | 0.044 |
| binary M, a = 0 | 250 | nonparametric | 2000 | 0 / 0 | 0.987 | 0.954 | -0.0330 (0.0040) | 0.85 | 0.013 | 0.046 |
| binary M, a = 0 | 250 | model | 2000 | 0 / 0 | 0.959 | 0.957 | -0.0020 (0.0034) | 0.99 | 0.042 | 0.043 |
| binary M, a = 0 | 1000 | parametric | 2000 | 0 / 0 | 0.999 | 0.954 | -0.0450 (0.0046) | 0.58 | 0.001 | 0.046 |
| binary M, a = 0 | 1000 | nonparametric | 2000 | 0 / 0 | 0.999 | 0.952 | -0.0470 (0.0047) | 0.59 | 0.002 | 0.049 |
| binary M, a = 0 | 1000 | model | 2000 | 0 / 0 | 0.952 | 0.952 | +0.0000 (0.0038) | 0.97 | 0.048 | 0.048 |
