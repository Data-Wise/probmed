#' Extract a Mediation Structure from Fitted Models
#'
#' @description
#' Reads the treatment, mediator and outcome paths from fitted models into an
#' object that \code{\link{pmed}()} accepts. The function comes from the medfit
#' package and is re-exported here for convenience.
#'
#' @param object The fitted mediator model (\code{lm} or \code{glm}), or a fitted
#'   lavaan model that holds both equations.
#' @param ... Arguments passed to the medfit method. The ones used most often:
#'   \itemize{
#'     \item \code{model_y}: the fitted outcome model (for \code{lm} and
#'       \code{glm}; not used for lavaan)
#'     \item \code{treatment}: name of the treatment variable
#'     \item \code{mediator}: name of the mediator variable
#'   }
#'
#' @return For one mediator, a \code{medfit::MediationData} object, or a
#'   \code{medfit::InteractionMediationData} object when the outcome model has a
#'   treatment-by-mediator interaction. Several parallel mediators give a
#'   \code{medfit::ParallelMediationData} object. medfit can return other classes,
#'   which \code{pmed()} does not accept.
#'
#' @examples
#' set.seed(123)
#' n <- 200
#' data <- data.frame(X = rbinom(n, 1, 0.5), C = rnorm(n))
#' data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
#' data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)
#'
#' fit_m <- lm(M ~ X + C, data = data)
#' fit_y <- lm(Y ~ X + M + C, data = data)
#' extract <- extract_mediation(fit_m, model_y = fit_y, treatment = "X", mediator = "M", data = data)
#' pmed(extract, method = "plugin")
#'
#' @seealso \code{\link[medfit]{extract_mediation}} for full documentation.
#'
#'   medfit's articles describe each model route that \code{pmed()} reads:
#'   \itemize{
#'     \item \href{https://data-wise.github.io/medfit/articles/extraction.html}{Extraction}
#'       from fitted models
#'     \item \href{https://data-wise.github.io/medfit/articles/model-simple.html}{Simple mediation}
#'     \item \href{https://data-wise.github.io/medfit/articles/model-glm-families.html}{GLM families}
#'       (binary mediators and outcomes)
#'     \item \href{https://data-wise.github.io/medfit/articles/model-interaction.html}{Treatment-by-mediator interaction}
#'     \item \href{https://data-wise.github.io/medfit/articles/model-parallel.html}{Parallel mediators}
#'     \item \href{https://data-wise.github.io/medfit/articles/model-lavaan.html}{lavaan models}
#'     \item \href{https://data-wise.github.io/medfit/articles/model-weights.html}{Weighted models}
#'   }
#'
#'   The probmed article "Using probmed with medfit"
#'   (\code{vignette("medfit-integration", package = "probmed")}) states which extracts
#'   \code{pmed()} accepts.
#' @importFrom medfit extract_mediation
#' @export
#' @usage extract_mediation(object, ...)
#' @name extract_mediation
NULL


#' Compute P_med: Probabilistic Effect Size for Mediation
#'
#' @description
#' Compute \eqn{P_{med}}, a scale-free probabilistic effect size for mediation
#' analysis, along with the natural indirect effect on the response scale and the
#' product of coefficients (\eqn{a \times b}).
#' Provides point estimates and confidence intervals.
#'
#' \eqn{P_{med}} represents
#' \eqn{P(Y(x, M(x)) > Y(x, M(x^*))) + \tfrac12 P(Y(x, M(x)) = Y(x, M(x^*)))}:
#' the probability that the outcome under treatment with the mediator at its
#' treated level exceeds the outcome under treatment with the mediator at its
#' control level (a one-half correction is added for ties). Both potential
#' outcomes hold treatment at \eqn{x}, so only the mediator input varies.
#' The shared treatment term cancels with an additive Gaussian outcome.
#' With a binary outcome it can change the risk difference and the score.
#'
#' @param object Either:
#'   \itemize{
#'     \item A \code{formula} for the outcome model (most common; see
#'       \code{\link{pmed-formula}} for its arguments and limits)
#'     \item A \code{medfit::MediationData} object from \code{extract_mediation()}
#'     \item A \code{medfit::InteractionMediationData} object (treatment-by-mediator
#'       interaction; see \code{\link{pmed-InteractionMediationData}})
#'     \item A \code{medfit::ParallelMediationData} object (several mediators; see
#'       \code{\link{pmed-ParallelMediationData}})
#'   }
#' @param ... Additional arguments passed to methods (see method documentation)
#'
#' @return \code{PmedResult} object containing:
#'   \itemize{
#'     \item \code{estimate}: P_med point estimate
#'     \item \code{ci_lower}, \code{ci_upper}: Confidence interval bounds
#'     \item \code{nie_estimate}, \code{nie_ci_lower}, \code{nie_ci_upper}: natural indirect
#'       effect on the response scale (see Details) and its interval
#'     \item \code{ie_estimate}: coefficient product on the fitted scales
#'     \item \code{ie_ci_lower}, \code{ie_ci_upper}: IE confidence interval
#'     \item \code{boot_estimates}: Bootstrap distribution (if applicable)
#'     \item \code{method}: Inference method used
#'   }
#'
#' @section Methods:
#' Available inference methods via \code{method} argument:
#' \itemize{
#'   \item \code{"parametric_bootstrap"} (default): Draw coefficients from a fitted normal approximation
#'   \item \code{"nonparametric_bootstrap"}: Resample rows and refit both equations
#'   \item \code{"model_bootstrap"}: Simulate responses and refit both equations
#'   \item \code{"mbco"}: Invert a likelihood-ratio test for Gaussian models
#'   \item \code{"plugin"}: Point estimate only, no CI
#' }
#'
#' @details
#' For additive Gaussian extracted models, the plug-in may use a latent
#' mediator without an observed mediator column. The nonparametric bootstrap
#' requires observed variables for refitting.
#'
#' The natural indirect effect (NIE) is
#' \eqn{E[Y(x, M(x))] - E[Y(x, M(x^*))]}, with treatment held at the same level as in
#' \eqn{P_{med}}: a risk difference for a binary outcome, in the outcome's units for a Gaussian one.
#' (Some authors call it the total natural indirect effect.) It is computed from the coefficients
#' without simulation and averaged over the observed covariate rows. For a binary outcome
#' \eqn{NIE = 2 P_{med} - 1}. \eqn{P_{med}} is computed without simulation too, unless the call says
#' \code{evaluator = "simulate"} (see \code{\link{pmed-formula}}). Reading either as causal needs no unmeasured confounding of the
#' treatment-mediator, treatment-outcome and mediator-outcome relations, and no mediator-outcome
#' confounder that the treatment affects. \code{method = "mbco"} with several mediators gives no
#' NIE interval, because its limits can be too narrow (GitHub #248).
#'
#' With a Gaussian mediator and a logistic outcome model, the NIE of every bootstrap draw is integrated
#' numerically for every row, so large data take longer: with 1,000 draws, about 40 seconds for 50,000
#' rows on a laptop. Fewer draws (\code{n_boot}) shorten it.
#'
#' @examples
#' # Basic example with formula interface
#' set.seed(123)
#' n <- 200
#' data <- data.frame(X = rnorm(n), C = rnorm(n))
#' data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
#' data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)
#'
#' # Compute with parametric bootstrap
#' result <- pmed(
#'   Y ~ X + M + C,
#'   formula_m = M ~ X + C,
#'   data = data,
#'   treatment = "X",
#'   mediator = "M",
#'   method = "parametric_bootstrap",
#'   n_boot = 500
#' )
#' print(result)
#'
#' # View bootstrap distribution
#' summary(result)
#' plot(result)
#'
#' @seealso \code{\link{pmed-formula}} for the formula interface,
#'   \code{\link{extract_mediation}} for extracting from fitted models,
#'   \code{\link{pmed-ParallelMediationData}} for several mediators acting together, and
#'   \code{\link{pmed_probability_sensitivity}} for sensitivity analyses of the result
#' @export
pmed <- S7::new_generic("pmed", dispatch_args = "object")
