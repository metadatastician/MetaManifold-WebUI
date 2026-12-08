# SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
# SPDX-License-Identifier: MPL-2.0

# Wald vs likelihood-ratio test for the two-group Dirichlet-multinomial contrast
# log(alpha_j / alpha_r) between groups, under the null (no group effect).
suppressMessages(library(MGLM))
args <- commandArgs(TRUE); nper <- as.integer(args[1]); reps <- as.integer(args[2])
set.seed(20261130 + nper)
alpha <- c(40, 30, 20, 12, 8, 5, 3, 2); K <- length(alpha)
X <- cbind(1, rep(c(0, 1), each = nper))
nll <- function(th, y) {
  A <- exp(X %*% matrix(th, 2, K)); m <- rowSums(y); a0 <- rowSums(A)
  -sum(lgamma(a0) - lgamma(a0 + m) + rowSums(lgamma(y + A) - lgamma(A)))
}
r <- 1  # reference taxon: the most abundant
pw <- pl <- numeric(0); skipped <- 0; mglm_errors <- 0
for (rep in seq_len(reps)) {
  m <- sample(2000:6000, 2 * nper, replace = TRUE)
  y <- rdirmn(n = 2 * nper, size = m, alpha = alpha)
  mg <- tryCatch(suppressWarnings(MGLMreg.fit(Y = y, X = X, dist = "DM")), error = function(e) NULL)
  if (is.null(mg)) mglm_errors <- mglm_errors + 1
  start <- if (is.null(mg)) c(rbind(log(10 * colMeans(y / rowSums(y))), 0)) else c(mg@coefficients)
  full <- optim(start, nll, y = y, method = "BFGS", control = list(maxit = 5000, reltol = 1e-12))
  if (full$convergence != 0) { skipped <- skipped + 1; next }
  V <- tryCatch(solve(optimHess(full$par, nll, y = y)), error = function(e) NULL)
  if (is.null(V)) next
  B <- matrix(full$par, 2, K)
  for (j in setdiff(seq_len(K), r)) {
    a <- 2 * j; b <- 2 * r
    est <- B[2, j] - B[2, r]; se <- sqrt(V[a, a] + V[b, b] - 2 * V[a, b])
    pw <- c(pw, 2 * pnorm(-abs(est / se)))
    # Constrained: B[2, j] = B[2, r]. Drop B[2, j] and reinsert it.
    expand <- function(t) { th <- append(t, t[b], after = a - 1); th }
    con <- optim(full$par[-a], function(t) nll(expand(t), y), method = "BFGS",
                 control = list(maxit = 5000, reltol = 1e-12))
    lr <- max(0, 2 * (con$value - full$value))
    pl <- c(pl, pchisq(lr, 1, lower.tail = FALSE))
  }
}
ks <- function(p) as.numeric(suppressWarnings(ks.test(p, "punif"))$statistic)
cat(sprintf("MGLM errors %d, skipped %d; %2d vs %2d: n=%4d  Wald P(p<.05)=%.3f P(p<.01)=%.3f KS=%.3f | LRT P(p<.05)=%.3f P(p<.01)=%.3f KS=%.3f\n",
    mglm_errors, skipped, nper, nper, length(pw), mean(pw < .05), mean(pw < .01), ks(pw), mean(pl < .05), mean(pl < .01), ks(pl)))
