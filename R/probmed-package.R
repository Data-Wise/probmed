#' probmed: Probabilistic Effect Sizes for Causal Mediation Analysis
#'
#' @aliases probmed
#' @description
#' Let \eqn{x} denote treatment and \eqn{x^*}{x*} control. Hold treatment
#' fixed at \eqn{x} and compare \eqn{A = Y(x, M(x))} with
#' \eqn{B = Y(x, M(x^*))}{B = Y(x, M(x*))}. The comparison varies
#' only the mediator input.
#' The score is the probability that A exceeds B plus half the probability
#' of a tie.
#' \deqn{P_{med} = P(A > B) + 0.5 P(A = B)}{P_med = P(A > B) + 0.5 P(A = B)}
#' Scores above 0.5 mean that A exceeds B more often than B exceeds A.
#' Scores below 0.5 mean the reverse. A score of 0.5 can arise when all
#' pairs tie or when increases and decreases are equally likely.
#'
#' @section Key Features:
#' \itemize{
#'   \item \strong{Scale-free interpretation}: \eqn{P_{med} \in [0, 1]} is unchanged
#'         when the same strictly increasing transformation is applied to both outcomes
#'   \item \strong{Flexible estimation}: Works with GLMs, SEM (via lavaan), and
#'         other fitted models
#'   \item \strong{Comprehensive reporting}: Provides both \eqn{P_{med}} and the natural
#'         indirect effect on the response scale, with confidence intervals
#'   \item \strong{Multiple mediators}: Supports parallel mediation structures
#'   \item \strong{Bootstrap inference}: Parametric and nonparametric bootstrap
#'         for confidence intervals
#'   \item \strong{S7 OOP architecture}: Modern, type-safe object system for
#'         extensibility
#' }
#'
#' @section Main Functions:
#' \itemize{
#'   \item \code{\link{pmed}}: Compute \eqn{P_{med}} from formulas or extracted objects
#'   \item \code{\link{extract_mediation}}: Extract mediation structure from fitted models
#' }
#'
#' @section Supported Model Types:
#' \itemize{
#'   \item \strong{lm/glm}: Native support for linear and generalized linear models
#'   \item \strong{lavaan}: Structural Equation Models with FIML and robust estimators
#'   \item \strong{mediation}: Direct integration with mediate() objects
#' }
#'
#' @section Getting Started:
#' The basic workflow involves three steps:
#'
#' 1. Specify your mediation model (outcome and mediator formulas)
#' 2. Choose an inference method (parametric bootstrap recommended)
#' 3. Interpret results (both \eqn{P_{med}} and the natural indirect effect)
#'
#' \preformatted{
#' # Example workflow
#' library(probmed)
#'
#' # Generate example data
#' set.seed(123)
#' n <- 200
#' data <- data.frame(X = rnorm(n), C = rnorm(n))
#' data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
#' data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)
#'
#' # Compute P_med with bootstrap CI
#' result <- pmed(
#'   Y ~ X + M + C,
#'   formula_m = M ~ X + C,
#'   data = data,
#'   treatment = "X",
#'   mediator = "M",
#'   method = "parametric_bootstrap",
#'   n_boot = 1000
#' )
#'
#' print(result)
#' }
#'
#' @section Learn More:
#' \itemize{
#'   \item \href{https://data-wise.github.io/probmed/}{Package Website}
#'   \item \code{vignette("introduction", package = "probmed")}
#'   \item \code{vignette("lavaan-integration", package = "probmed")}
#'   \item \code{vignette("mediation-integration", package = "probmed")}
#' }
#'
#' @references
#' Imai, K., Keele, L., & Tingley, D. (2010). A general approach to causal
#' mediation analysis. \emph{Psychological Methods}, 15(4), 309-334.
#'
#' MacKinnon, D. P. (2008). \emph{Introduction to Statistical Mediation Analysis}.
#' Lawrence Erlbaum Associates.
#'
#' @keywords internal
"_PACKAGE"

## usethis namespace: start
## usethis namespace: end
NULL
