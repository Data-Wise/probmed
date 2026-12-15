.onLoad <- function(libname, pkgname) {
  # Register S7 methods for proper dispatch
  S7::methods_register()
  # The NAMESPACE S3method() entry for the catalog print method does not take
  # effect in this package (observed with the top-level S7::method(print, ...)
  # definitions present), so register the S3 method explicitly.
  .S3method("print", "probmed_sensitivity_catalog")
}
