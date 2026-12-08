# SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
# SPDX-License-Identifier: MPL-2.0

suppressMessages(library(MGLM)); library(parallel)
set.seed(3)
nper <- 12; X <- cbind(1, rep(c(0, 1), each = nper))
nll <- function(th, y, K) {
  A <- exp(X %*% matrix(th, 2, K)); m <- rowSums(y); a0 <- rowSums(A)
  -sum(lgamma(a0) - lgamma(a0 + m) + rowSums(lgamma(y + A) - lgamma(A)))
}
for (K in c(8, 32, 64, 128)) {
  alpha <- rev(sort(rgamma(K, 1))) * 120 / 1
  y <- rdirmn(n = 2 * nper, size = sample(2000:6000, 2 * nper, TRUE), alpha = alpha)
  y <- y[, colSums(y[1:nper, ]) > 0 & colSums(y[-(1:nper), ]) > 0]; K <- ncol(y)
  t_full <- system.time(mg <- tryCatch(suppressWarnings(MGLMreg.fit(Y = y, X = X, dist = "DM")), error = function(e) NULL))[["elapsed"]]
  if (is.null(mg)) { cat("K", K, "MGLM error\n"); next }
  th <- c(mg@coefficients); b <- 2
  one <- function(j) { a <- 2 * j; expand <- function(t) append(t, t[b], after = a - 1)
    optim(th[-a], function(t) nll(expand(t), y, K), method = "BFGS", control = list(maxit = 2000, reltol = 1e-10))$value }
  js <- 2:K
  t_serial <- system.time(v1 <- sapply(js, one))[["elapsed"]]
  t_par <- system.time(v2 <- unlist(mclapply(js, one, mc.cores = detectCores())))[["elapsed"]]
  cat(sprintf("taxa %3d: full MGLM fit %.2fs | LRT %d constrained fits: serial %.2fs, %d cores %.2fs (%.1fx)\n",
              K, t_full, length(js), t_serial, detectCores(), t_par, t_serial / t_par))
}
