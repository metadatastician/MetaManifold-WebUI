# SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
# SPDX-License-Identifier: MPL-2.0

suppressMessages(library(MGLM)); library(parallel)
set.seed(3)
nper <- 12; X <- cbind(1, rep(c(0, 1), each = nper))
nll <- function(th, y, K) {
  A <- exp(X %*% matrix(th, 2, K)); m <- rowSums(y); a0 <- rowSums(A)
  -sum(lgamma(a0) - lgamma(a0 + m) + rowSums(lgamma(y + A) - lgamma(A)))
}
# Analytic gradient: d nll / d alpha_ij, then chain through alpha = exp(X beta).
grad <- function(th, y, K) {
  A <- exp(X %*% matrix(th, 2, K)); m <- rowSums(y); a0 <- rowSums(A)
  G <- -(digamma(a0) - digamma(a0 + m) + digamma(y + A) - digamma(A)) * A
  c(crossprod(X, G))
}
for (K in c(8, 32, 64, 128)) {
  alpha <- rev(sort(rgamma(K, 1))) * 120
  y <- rdirmn(n = 2 * nper, size = sample(2000:6000, 2 * nper, TRUE), alpha = alpha)
  y <- y[, colSums(y[1:nper, ]) > 0 & colSums(y[-(1:nper), ]) > 0]; K <- ncol(y)
  mg <- tryCatch(suppressWarnings(MGLMreg.fit(Y = y, X = X, dist = "DM")), error = function(e) NULL)
  if (is.null(mg)) { cat("K", K, "MGLM error\n"); next }
  th <- c(mg@coefficients); b <- 2
  # Check the gradient against finite differences once.
  fd <- sapply(seq_along(th), function(i) { e <- replace(numeric(length(th)), i, 1e-6)
    (nll(th + e, y, K) - nll(th - e, y, K)) / 2e-6 })
  gerr <- max(abs(fd - grad(th, y, K)))
  one <- function(j, use_grad) {
    a <- 2 * j
    expand <- function(t) append(t, t[b], after = a - 1)
    gr <- if (use_grad) function(t) { g <- grad(expand(t), y, K); g[b] <- g[b] + g[a]; g[-a] } else NULL
    optim(th[-a], function(t) nll(expand(t), y, K), gr, method = "BFGS",
          control = list(maxit = 2000, reltol = 1e-10))$value
  }
  js <- 2:K
  t_fd <- if (K <= 64) system.time(v1 <- sapply(js, one, use_grad = FALSE))[["elapsed"]] else NA
  t_an <- system.time(v2 <- sapply(js, one, use_grad = TRUE))[["elapsed"]]
  t_anp <- system.time(v3 <- unlist(mclapply(js, one, use_grad = TRUE, mc.cores = 4)))[["elapsed"]]
  agree <- if (K <= 64) max(abs(v1 - v2)) else NA
  cat(sprintf("taxa %3d: full fit %.2fs | LRT finite-diff %s | analytic serial %.2fs | analytic 4 cores %.2fs | max |Δ nll| %s | grad err %.1e\n",
      K, system.time(MGLMreg.fit(Y = y, X = X, dist = "DM"))[["elapsed"]],
      ifelse(is.na(t_fd), "skipped", sprintf("%.2fs", t_fd)), t_an, t_anp,
      ifelse(is.na(agree), "n/a", sprintf("%.1e", agree)), gerr))
}
