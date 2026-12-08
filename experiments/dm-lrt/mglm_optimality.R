# SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
# SPDX-License-Identifier: MPL-2.0

suppressMessages(library(MGLM))
set.seed(3)
nper <- 12; X <- cbind(1, rep(c(0, 1), each = nper))
nll <- function(th, y, K) {
  A <- exp(X %*% matrix(th, 2, K)); m <- rowSums(y); a0 <- rowSums(A)
  -sum(lgamma(a0) - lgamma(a0 + m) + rowSums(lgamma(y + A) - lgamma(A)))
}
grad <- function(th, y, K) {
  A <- exp(X %*% matrix(th, 2, K)); m <- rowSums(y); a0 <- rowSums(A)
  G <- -(digamma(a0) - digamma(a0 + m) + digamma(y + A) - digamma(A)) * A
  c(crossprod(X, G))
}
for (K in c(8, 32, 64)) {
  alpha <- rev(sort(rgamma(K, 1))) * 120
  y <- rdirmn(n = 2 * nper, size = sample(2000:6000, 2 * nper, TRUE), alpha = alpha)
  y <- y[, colSums(y[1:nper, ]) > 0 & colSums(y[-(1:nper), ]) > 0]; K <- ncol(y)
  mg <- suppressWarnings(MGLMreg.fit(Y = y, X = X, dist = "DM"))
  th <- c(mg@coefficients)
  pol <- optim(th, nll, grad, y = y, K = K, method = "BFGS", control = list(maxit = 20000, reltol = 1e-14))
  cat(sprintf("K=%3d: MGLM nll %.4f (iter %d, max|grad| %.2e, max|coef| %.1f) | polished nll %.4f (max|grad| %.2e, max|coef| %.1f) | gain %.3g\n",
      K, nll(th, y, K), mg@iter, max(abs(grad(th, y, K))), max(abs(th)),
      pol$value, max(abs(grad(pol$par, y, K))), max(abs(pol$par)), nll(th, y, K) - pol$value))
}
