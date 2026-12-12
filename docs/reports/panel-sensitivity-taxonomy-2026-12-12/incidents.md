# Incidents (failures only)
1. Spec rev 3 (Codex + Fable): "different estimand" label for method 2 contradicted Definition 1; relabeled
   "P_med with A5 relaxed" (same functional, different joint law).
2. Method 1 is named `residual_correlation` (the A2 parameter) yet its probability is evaluated under A5; docs
   needed a caveat "not a complete joint specification when confounding and cross-world dependence vary together".
3. `pmed_sensitivity()` docs say A2/A5 analyses are out of scope; two functions now both called "...sensitivity"
   answer different questions on different estimands (ratio vs probability); a user cannot tell from the name.
4. `incr_sensitivity()` silently reuses the M-Y ratio bias on an incremental curve (delegation hides which
   assumption and scale).
5. Manuscript label drift: A5's name was changed 2026-07-19 because it was byte-identical to A2's label; the
   mediator half of A5 was added by a 2026-07-10 audit fix. Labels in code and paper can diverge.
6. Four of the five modern estimands have no sensitivity analysis; no place says so.
7. Ten Codex review findings were all inside one function; none concerned naming, but each assumed the reader knew
   which assumption the function relaxed.
