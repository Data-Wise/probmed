#' @import S7
#' @importFrom stats coef vcov nobs glm predict rnorm quantile sd formula terms
#' @importFrom methods initialize is
NULL

.onLoad <- function(libname, pkgname) {
  # Register S7 methods for dynamic dispatch
  S7::methods_register()
  invisible()
}
