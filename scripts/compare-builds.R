# Compare two installed probmed builds call by call (plan task P1b, tasks/plan-release-0.8.0.md).
#
#   Rscript scripts/compare-builds.R OLD_LIB NEW_LIB [--allow=path1,path2] [--change=CALLS::path1,path2] [--print]
#     [--simulate | --simulate-both]
#
# OLD_LIB and NEW_LIB are library folders that hold one probmed build each. Each build runs the same calls in its own
# session, with the same R and the other packages from the usual libraries (set R_LIBS for another medfit). Compared:
# every property of the result by content, warnings, errors, the random-number state and the next draws. The stored
# call is not compared, and environments are ignored.
# --simulate adds evaluator = "simulate" to the new build's calls that can simulate P_med (one mediator, not "mbco"), to
# compare with a build before 0.9.0, which always simulated there.
# --allow names paths that may be NEW, such as `nie_estimate` or `diagnostics$evaluator`; a changed or lost value
# never passes. --print also reports changed printouts (off by default, because a release may change the layout).
# --change names values that may change, for the calls whose name matches the regular expression CALLS. It can be repeated.
# A call for which none of its named values changes is a difference too, so an expected change cannot go missing.
# --simulate-both adds evaluator = "simulate" to both builds.
# Exit status: 0 when nothing differs apart from the allowed additions, 1 otherwise.

# --- Pure pieces (tested in tests/testthat/test-compare-builds.R) ---------------------------------------------------

# A plain copy: S7 objects become lists of their properties, formulas and functions become text, no environments.
cb_plain <- function(x) {
  if (is.environment(x)) return("<environment>")
  if (is.function(x) || is.language(x)) return(paste(deparse(x), collapse = "\n"))
  if (inherits(x, "S7_object")) {
    props <- setdiff(S7::prop_names(x), "call")
    out <- lapply(stats::setNames(props, props), function(p) cb_plain(S7::prop(x, p)))
    extra <- setdiff(names(attributes(x)), c(S7::prop_names(x), "class", "S7_class"))
    if (length(extra)) out[["<attributes>"]] <- lapply(stats::setNames(extra, extra), function(a) cb_plain(attr(x, a, TRUE)))
    return(c(list("<class>" = class(x)[1]), out))
  }
  at <- attributes(x)
  at <- at[setdiff(names(at), c("names", ".Environment", "srcref"))]
  if (is.list(x)) {
    nm <- names(x)
    if (is.null(nm)) nm <- rep("", length(x))
    nm[nm == ""] <- paste0("[", seq_along(x), "]")[nm == ""]
    out <- stats::setNames(lapply(unclass(x), cb_plain), nm)
    if (length(at)) out[["<attributes>"]] <- lapply(at, cb_plain)
    return(out)
  }
  if (!length(at)) return(x)
  list("<value>" = stats::setNames(as.vector(unclass(x)), names(x)), "<attributes>" = lapply(at, cb_plain))
}

# One entry per leaf, named by its path. An empty list is a leaf.
cb_flat <- function(x, path = "") {
  if (!is.list(x) || !length(x)) return(stats::setNames(list(x), path))
  nm <- make.unique(names(x))
  sep <- if (nzchar(path)) "$" else ""
  do.call(c, unname(Map(function(v, n) cb_flat(v, paste0(path, sep, n)), x, nm)))
}

cb_show <- function(x) {
  s <- if (is.null(x)) "NULL" else paste(utils::head(format(x, digits = 15), 3), collapse = ", ")
  substr(gsub("\n", " ", s), 1, 150)
}

# A new path passes when it, or a parent of it, is allowed. Changed and lost paths never pass.
cb_allowed <- function(path, allow) {
  any(vapply(allow, function(a) path == a || startsWith(path, paste0(a, "$")), logical(1)))
}

# "CALLS::path1,path2" as a list of the two.
cb_change_rule <- function(text) {
  parts <- strsplit(text, "::", fixed = TRUE)[[1L]]
  if (length(parts) != 2L) stop("--change needs CALLS::path1,path2")
  list(calls = parts[1L], paths = strsplit(parts[2L], ",", fixed = TRUE)[[1L]])
}

cb_compare <- function(old, new, allow = character(), change = list()) {
  none <- data.frame(case = character(), path = character(), what = character(), old = character(), new = character())
  one <- function(case) {
    if (is.null(new[[case]]) || is.null(old[[case]])) {
      return(data.frame(case = case, path = "", what = "case missing", old = "", new = ""))
    }
    a <- cb_flat(old[[case]])
    b <- cb_flat(new[[case]])
    row <- function(p, what) {
      data.frame(case = case, path = p, what = what, old = if (p %in% names(a)) cb_show(a[[p]]) else "",
                 new = if (p %in% names(b)) cb_show(b[[p]]) else "")
    }
    # A call that stops in one build only is one difference, not one for every property.
    ends <- vapply(list(a, b), function(v) if (is.null(v[["<outcome>"]])) "" else v[["<outcome>"]], "")
    if (ends[1] != ends[2]) {
      say <- function(v, end) if (end == "error") paste("error:", cb_show(v[["message"]])) else end
      return(data.frame(case = case, path = "<outcome>", what = "changed", old = say(a, ends[1]), new = say(b, ends[2])))
    }
    both <- intersect(names(a), names(b))
    changed <- both[!vapply(both, function(p) identical(a[[p]], b[[p]]), logical(1))]
    rules <- Filter(function(r) grepl(r$calls, case), change)
    expected <- as.character(unlist(lapply(rules, function(r) r$paths)))
    moved <- changed[vapply(changed, cb_allowed, logical(1), allow = expected)]
    changed <- setdiff(changed, moved)
    # Other random numbers alone are not a changed result.
    still <- if (length(rules) && !length(setdiff(sub("[$].*", "", moved), c("rng", "next_draws"))) && ends[1] == "result") row("", "no expected change")
    added <- setdiff(names(b), names(a))
    added <- added[!vapply(added, cb_allowed, logical(1), allow = allow)]
    do.call(rbind, c(list(none), list(still), lapply(changed, row, "changed"), lapply(setdiff(names(a), names(b)), row, "lost"),
                     lapply(added, row, "new")))
  }
  do.call(rbind, c(list(none), lapply(union(names(old), names(new)), one)))
}

# --- The calls ------------------------------------------------------------------------------------------------------

cb_data <- function(n = 200) {
  set.seed(80)
  d <- data.frame(X = rep(0:1, n / 2), C = stats::rnorm(n), G = factor(sample(1:3, n, TRUE)))
  d$arm <- factor(ifelse(d$X == 1, "trt", "ctl"))
  d$M <- 1 + 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$M2 <- 0.3 * d$X + stats::rnorm(n)
  d$Mb <- stats::rbinom(n, 1, stats::plogis(-0.3 + 0.8 * d$X + 0.4 * d$C))
  d$Y <- 0.4 * d$M + 0.3 * d$M2 + 0.2 * d$X * d$M + 0.2 * d$C + stats::rnorm(n, sd = 1.7)
  d$Yb <- stats::rbinom(n, 1, stats::plogis(-0.5 + 0.7 * d$M + 0.3 * d$X))
  d$Ybb <- stats::rbinom(n, 1, stats::plogis(-0.2 + 0.7 * d$Mb + 0.3 * d$C))
  d$Yr <- replace(integer(n), 1:7, 1L) # rare: incomplete bootstraps
  d$w <- stats::runif(n, 0.5, 2)
  d$XM <- d$X * d$M
  d$logM <- log(d$M + 10)
  d
}

# Each extract and formula fit is built inside its call, so a stop in medfit is recorded too.
cb_cases <- function(d) {
  methods <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")
  bin <- stats::binomial()
  pro <- stats::binomial("probit")
  ex <- function(m, y, treatment = "X", mediator = "M", ...) {
    medfit::extract_mediation(m, model_y = y, treatment = treatment, mediator = mediator, data = d, ...)
  }
  par <- function(rhs, treatment, y = NULL, contrasts = NULL) {
    fit <- function(resp, x) {
      form <- stats::reformulate(x, resp)
      eval(bquote(stats::lm(.(form), data = d, contrasts = .(contrasts))))
    }
    if (is.null(y)) y <- c(setdiff(rhs, "0"), "M", "M2")
    ex(fit("M", rhs), fit("Y", y), treatment, c("M", "M2"), mediator_models = list(fit("M2", rhs)), structure = "parallel")
  }
  models <- list(
    gg = function() ex(lm(M ~ X + C + G, d), lm(Y ~ X + M + C + G, d)),
    gb = function() ex(lm(M ~ X + C, d), glm(Yb ~ X + M + C, bin, d)),
    gprobit = function() ex(lm(M ~ X + C, d), glm(Yb ~ X + M + C, pro, d)),
    bg = function() ex(glm(Mb ~ X + C, bin, d), glm(Y ~ X + Mb + C, data = d), mediator = "Mb"),
    bb = function() ex(glm(Mb ~ X + C, bin, d), glm(Ybb ~ X + Mb + C, bin, d), mediator = "Mb"),
    rare = function() ex(lm(M ~ X, d), glm(Yr ~ X + M, bin, d)),
    xm = function() ex(lm(M ~ X + C, d), lm(Y ~ X * M + C, d)),
    parallel = function() par(c("X", "C"), "X"),
    parallel_factor = function() par("arm", "armtrt"),
    lavaan = function() {
      fit <- lavaan::sem("M ~ a * X + C\nY ~ b * M + X + C", data = d)
      medfit::extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y")
    },
    no_sd = function() {
      fit <- lavaan::sem("M ~ a * X\nY ~ b * M + X", data = d)
      e <- medfit::extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y")
      e@sigma_m <- e@sigma_y <- NULL
      e
    },
    # Inputs that 0.7.6 stops or warns about
    stop_weights = function() ex(lm(M ~ X + C, d), lm(Y ~ X + M + C, d, weights = w)),
    stop_weights_poly = function() ex(lm(M ~ X, d), lm(Y ~ X + M + poly(C, 2), d, weights = w)),
    stop_product = function() ex(lm(M ~ X, d), lm(Y ~ X + M + XM, d)),
    stop_product_term = function() ex(lm(M ~ X, d), lm(Y ~ X + M + I(XM^2), d)),
    stop_contrasts = function() {
      e <- d
      stats::contrasts(e$G) <- "contr.sum"
      medfit::extract_mediation(lm(M ~ X + G, e), model_y = glm(Yb ~ X + M + G, bin, e), treatment = "X",
                                mediator = "M", data = e)
    },
    stop_response = function() ex(lm(log(M + 10) ~ X, d), lm(Y ~ X + M, d)),
    stop_nonadditive = function() ex(lm(M ~ X * poly(C, 2), d), lm(Y ~ X + M, d)),
    stop_every_arm = function() par(c("0", "arm"), "armtrt"),
    stop_parallel_sum = function() par("arm", "arm1", contrasts = quote(list(arm = "contr.sum")))
  )
  contrasts <- list(c(0, 1), c(1, 0), c(0, 2), c(1, 1))
  out <- list()
  add <- function(name, f) out[[name]] <<- f
  for (k in names(models)) for (m in methods) for (x in if (startsWith(k, "stop")) contrasts[1] else contrasts) {
    local({
      model <- models[[k]]
      m <- m
      x <- x
      args <- list(x_ref = x[1], x_value = x[2], method = m, n_boot = 20, seed = 5)
      if (!grepl("parallel|every_arm", k)) args$n_sim <- 300
      # Each call keeps its own arguments: `args` changes below.
      call_with <- function(args) {
        force(args)
        function() do.call(pmed, c(list(model()), args))
      }
      add(sprintf("%s / %s / %g to %g", k, m, x[1], x[2]), call_with(args))
      if (x[1] == 0 && x[2] == 1 && k %in% c("gg", "gb", "xm", "parallel", "lavaan")) {
        add(sprintf("%s / %s / unseeded", k, m), call_with(args[names(args) != "seed"]))
      }
      if (k == "xm") {
        add(sprintf("xm / %s / %g to %g / x_ref", m, x[1], x[2]), call_with(c(args, outcome_treatment = "x_ref")))
      }
    })
  }
  for (m in methods) {
    local({
      m <- m
      fit <- function(fy, fm, ...) {
        function() pmed(fy, formula_m = fm, data = d, treatment = "X", mediator = "M", method = m, n_boot = 20, n_sim = 300, ...)
      }
      add(paste("formula /", m), fit(Y ~ X + M + poly(C, 2), M ~ X + C, seed = 5))
      add(paste("formula binary /", m), fit(Yb ~ X + M + C, M ~ X + C, family_y = bin, seed = 5))
      add(paste("formula X:M /", m), fit(Y ~ X * M, M ~ X, seed = 5))
      add(paste("formula unseeded /", m), fit(Y ~ X + M, M ~ X))
    })
  }
  add("probability sensitivity", function() pmed_probability_sensitivity(models$gg()))
  add("stop / unknown method", function() pmed(models$gg(), method = "none"))
  out
}

# May this call simulate P_med? Not with "mbco" or several mediators, which refuse evaluator = "simulate".
cb_simulates <- function(several, method) !several && !identical(method, "mbco")

# pmed() with evaluator = "simulate" where that applies.
cb_simulating <- function(pmed) {
  force(pmed)
  function(object, ..., method = "parametric_bootstrap") {
    several <- S7::S7_inherits(object, medfit::ParallelMediationData)
    if (cb_simulates(several, method)) pmed(object, ..., method = method, evaluator = "simulate") else pmed(object, ..., method = method)
  }
}

# One call: its result or error, its warnings, its printout, and what it did to the random numbers.
cb_run <- function(f) {
  set.seed(1)
  warnings <- character()
  value <- withCallingHandlers(
    tryCatch(f(), error = function(e) structure(list(conditionMessage(e), class(e)), names = c("message", "class"), failed = TRUE)),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  rng <- .Random.seed
  draws <- c(stats::runif(2), stats::rnorm(2))
  failed <- isTRUE(attr(value, "failed"))
  attr(value, "failed") <- NULL
  printed <- if (failed) character() else utils::capture.output(print(value), print(summary(value)))
  list(result = c(list("<outcome>" = if (failed) "error" else "result"), cb_plain(value)),
       other = list(warnings = warnings, rng = rng, next_draws = draws), printed = printed)
}

cb_worker <- function(lib, file, simulate = FALSE) {
  library("probmed", lib.loc = lib, character.only = TRUE)
  if (simulate) assign("pmed", cb_simulating(probmed::pmed), envir = globalenv())
  found <- normalizePath(find.package("probmed"))
  if (!startsWith(found, normalizePath(lib))) stop("probmed was loaded from ", found, ", not from ", lib)
  cases <- cb_cases(cb_data())
  packages <- c("medfit", "S7", "nloptr", "lavaan", "lpSolve")
  versions <- vapply(packages, function(p) if (requireNamespace(p, quietly = TRUE)) as.character(utils::packageVersion(p)) else "none", "")
  saveRDS(list(version = as.character(utils::packageVersion("probmed")), packages = c(R = R.version.string, versions),
               runs = lapply(cases, cb_run)), file)
}

cb_main <- function(args) {
  this <- normalizePath(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1]))
  if (identical(args[1], "--worker")) return(cb_worker(args[2], args[3], identical(args[4], "--simulate")))
  libs <- args[!startsWith(args, "--")]
  if (length(libs) != 2L) stop("Usage: Rscript scripts/compare-builds.R OLD_LIB NEW_LIB [--allow=a,b] [--change=CALLS::a,b] [--print] [--simulate | --simulate-both]")
  allow <- strsplit(sub("^--allow=", "", grep("^--allow=", args, value = TRUE)), ",")
  allow <- as.character(unlist(allow))
  change <- lapply(sub("^--change=", "", grep("^--change=", args, value = TRUE)), cb_change_rule)
  files <- c(tempfile(fileext = ".rds"), tempfile(fileext = ".rds"))
  jobs <- lapply(1:2, function(i) {
    parallel::mcparallel(system2(file.path(R.home("bin"), "Rscript"), shQuote(c(this, "--worker", libs[i], files[i], if ("--simulate-both" %in% args || (i == 2L && "--simulate" %in% args)) "--simulate"))))
  })
  status <- unlist(parallel::mccollect(jobs))
  if (any(status != 0L) || !all(file.exists(files))) stop("A build did not finish its calls.")
  old <- readRDS(files[1])
  new <- readRDS(files[2])
  if (!identical(old$packages, new$packages)) stop("The two sessions used different packages.")
  pick <- function(x, what) lapply(x$runs, function(r) if (what == "result") c(r$result, r$other) else list(printed = r$printed))
  outcome <- vapply(old$runs, function(r) r$result[["<outcome>"]], "")
  cat(sprintf("probmed %s against %s: %d calls, %d with a result and %d that stop in the old build\n", old$version, new$version,
              length(outcome), sum(outcome == "result"), sum(outcome == "error")))
  cat(paste(names(old$packages), old$packages, collapse = "; "), "\n")
  diff <- cb_compare(pick(old, "result"), pick(new, "result"), allow, change)
  if ("--print" %in% args) {
    shown <- cb_compare(pick(old, "printed"), pick(new, "printed"))
    cat(nrow(shown), "printouts changed\n")
  }
  if (nrow(diff)) {
    cat(nrow(diff), "differences in", length(unique(diff$case)), "calls:\n")
    for (i in seq_len(min(nrow(diff), 60L))) {
      cat(sprintf("- [%s] %s: %s\n    old: %s\n    new: %s\n", diff$what[i], diff$case[i], diff$path[i], diff$old[i], diff$new[i]))
    }
    if (nrow(diff) > 60L) cat("... and", nrow(diff) - 60L, "more\n")
  } else {
    cat("No differences", if (length(allow)) paste0("apart from the allowed additions (", paste(allow, collapse = ", "), ")"), "\n")
    if (length(change)) cat("Only the named values changed, and each named call changed.\n")
  }
  quit(status = if (nrow(diff)) 1L else 0L)
}

if (sys.nframe() == 0L) cb_main(commandArgs(trailingOnly = TRUE))
