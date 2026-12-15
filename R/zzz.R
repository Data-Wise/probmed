.onLoad <- function(libname, pkgname) {
  # Register S7 methods for proper dispatch
  S7::methods_register()
  # The NAMESPACE S3method() entry for the catalog print method is not honored
  # once S7::methods_register() has run, so register it explicitly.
  .S3method("print", "probmed_sensitivity_catalog")
}
