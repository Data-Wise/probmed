# Sensitivity range reporting

The extension to `gaussian_cross_world` adds a separate range
to `PmedProbabilitySensitivity`. Preserve the existing `range_attainable`
property and the current method identifiers.

## Interface

- Add `range_class_a` and the catalog output name `class_a_range`.
- Validate the lower and upper values and each endpoint flag separately.
- Label the ranges consistently in print, plots, and help.
- Test the existing methods for compatibility and preserve catalog IDs.
