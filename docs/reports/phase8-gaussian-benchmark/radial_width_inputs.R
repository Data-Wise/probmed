# The grid proposes interior points. The C++ checker certifies their losses,
# the baseline upper enclosure, and the conversion to probability widths.
certified_radial_widths <- function(executable, paired, cutoffs) {
  stopifnot(file.access(executable, 1L) == 0L)
  witness_grid <- function(cutoff) {
    grid <- expand.grid(rm = seq(.84, 1.16, by = .02), ry = seq(.84, 1.16, by = .02),
                        angle = (0:119) * pi / 60)
    budget <- cutoff - n * (f(grid$rm) + f(grid$ry)) - 1e-7
    grid <- grid[budget >= 0, ]
    budget <- budget[budget >= 0]
    transform(grid, du = sqrt(rm * budget) * cos(angle),
              dv = sqrt(ry * budget) * sin(angle))[c("rm", "ry", "du", "dv")]
  }
  grid_targets <- function(grid, x, y) {
    v <- y + grid$dv
    (x + grid$du) * v / sqrt(2 * (n * grid$ry + v^2 * grid$rm))
  }
  baseline_grid <- witness_grid(3.84145)
  widened_grids <- lapply(cutoffs, witness_grid)
  fields <- c("lr_a0", "lr_b0", "ci_lower", "ci_upper")
  archive_text <- utils::read.csv(archive_path, colClasses = setNames(rep("character", 4L), fields))
  saved_keys <- paste(archive_text$task, archive_text$rep)
  matched <- match(paste(paired$task, paired$rep), saved_keys)
  stopifnot(!anyDuplicated(saved_keys), !anyNA(matched))
  archive_text <- archive_text[matched, fields]
  stopifnot(all(vapply(fields, function(field) {
    identical(as.numeric(archive_text[[field]]), paired[[field]])
  }, logical(1))))
  probit_center <- pmax(1 - paired$ci_lower, paired$ci_upper)
  witnesses <- lapply(seq_len(nrow(paired)), function(i) {
    x <- paired$x[i]
    y <- paired$y[i]
    base <- grid_targets(baseline_grid, x, y)
    wide_witnesses <- lapply(widened_grids, function(grid) {
      wide <- grid_targets(grid, x, y)
      c(unlist(grid[which.min(wide), ]), unlist(grid[which.max(wide), ]))
    })
    c(stats::qnorm(probit_center[i] - epsilon) - 1e-9,
      stats::qnorm(probit_center[i] + epsilon) + 1e-9,
      unlist(baseline_grid[which.max(base), ]), unlist(wide_witnesses))
  })
  input <- tempfile()
  output <- tempfile()
  on.exit(unlink(c(input, output)))
  utils::write.table(cbind(row = seq_len(nrow(paired)), archive_text, do.call(rbind, witnesses)),
                     file = input, sep = " ", quote = FALSE, row.names = FALSE, col.names = FALSE)
  cutoff_text <- format(cutoffs, trim = TRUE, digits = 14L, scientific = FALSE)
  status <- system2(normalizePath(executable), args = cutoff_text, stdin = input, stdout = output)
  stopifnot(status == 0L)
  widths <- utils::read.table(output, col.names = c("row", "widened_lower", "baseline_lower",
                                                  "baseline_upper", "boxes"))
  stopifnot(identical(widths$row, rep(seq_len(nrow(paired)), each = length(cutoffs))),
            all(is.finite(as.matrix(widths))), all(widths$baseline_upper >= widths$baseline_lower),
            all(widths$baseline_lower > 0))
  widths$anchor <- rep(seq_along(cutoffs), times = nrow(paired))
  widths
}
