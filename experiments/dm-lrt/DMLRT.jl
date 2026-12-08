# SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
# SPDX-License-Identifier: MPL-2.0

# Prototype: likelihood-ratio test of the two-group Dirichlet-multinomial
# contrast log(alpha_Bj / alpha_Br) - log(alpha_Aj / alpha_Ar) = 0, with a
# guarded Newton fitter on exact derivatives. Not wired into MetaManifold.
module DMLRT

using SpecialFunctions: loggamma, digamma, trigamma
using LinearAlgebra

const ETA_MAX = 30.0        # |log alpha| bound: alpha in [1e-13, 1e13]
const MAXIT = 200

# Log-likelihood of one group's counts y (samples x taxa) at eta = log alpha,
# without the multinomial coefficient, and its gradient and Hessian in eta.
function group_terms(y::AbstractMatrix{<:Integer}, eta::AbstractVector{Float64})
    a = exp.(eta)
    a0 = sum(a)
    K = length(a)
    ll = 0.0
    g = zeros(K)          # d ll / d alpha
    d = zeros(K)          # diagonal part of d2 ll / d alpha2
    c = 0.0               # common part of d2 ll / d alpha2
    for i in axes(y, 1)
        m = sum(view(y, i, :))
        ll += loggamma(a0) - loggamma(a0 + m)
        c += trigamma(a0) - trigamma(a0 + m)
        dg = digamma(a0) - digamma(a0 + m)
        for k in 1:K
            yk = y[i, k]
            ll += loggamma(yk + a[k]) - loggamma(a[k])
            g[k] += dg + digamma(yk + a[k]) - digamma(a[k])
            d[k] += trigamma(yk + a[k]) - trigamma(a[k])
        end
    end
    grad = a .* g
    H = c .* (a * a') .+ Diagonal(a .^ 2 .* d) .+ Diagonal(a .* g)
    ll, grad, Matrix(H)
end

# eta = [eta_A; eta_B] = M * theta for a fixed linear map M.
function total(yA, yB, M, theta)
    eta = M * theta
    K = size(yA, 2)
    any(x -> !isfinite(x) || abs(x) > ETA_MAX, eta) && return (-Inf, nothing, nothing)
    lA, gA, HA = group_terms(yA, eta[1:K])
    lB, gB, HB = group_terms(yB, eta[K+1:end])
    geta = [gA; gB]
    Heta = zeros(2K, 2K)
    Heta[1:K, 1:K] = HA
    Heta[K+1:end, K+1:end] = HB
    lA + lB, M' * geta, M' * Heta * M
end

"""
    maximise(yA, yB, M, theta0) -> (ll, theta, converged, iterations)

Levenberg-damped Newton ascent. A step is taken only if it raises the
log-likelihood and keeps every |log alpha| within ETA_MAX; otherwise the
damping grows. Convergence: the gradient is small relative to the curvature
(Newton decrement below 1e-10).
"""
function maximise(yA, yB, M, theta0; maxit=MAXIT)
    theta = copy(theta0)
    ll, g, H = total(yA, yB, M, theta)
    isfinite(ll) || return (ll, theta, false, 0)
    lambda = 0.0
    for it in 1:maxit
        n = length(theta)
        step = nothing
        while true
            A = Symmetric(-H + lambda * I)
            F = cholesky(A; check=false)
            if issuccess(F)
                step = F \ g
                decrement = dot(g, step)
                if decrement < 1e-10
                    return (ll, theta, true, it)
                end
                cand = theta + step
                lc, gc, Hc = total(yA, yB, M, cand)
                if isfinite(lc) && lc >= ll
                    theta, ll, g, H = cand, lc, gc, Hc
                    lambda = lambda / 10
                    break
                end
            end
            lambda = max(10lambda, 1e-8 * (1 + maximum(abs, diag(H))))
            lambda > 1e20 && return (ll, theta, false, it)
        end
    end
    (ll, theta, false, maxit)
end

identity_map(K) = Matrix{Float64}(I, 2K, 2K)

# theta = [eta_A (K); delta (K) without delta_j]; delta_j is tied to delta_r.
function constrained_map(K, j, r)
    M = zeros(2K, 2K - 1)
    cols = [1:K; [K + k for k in 1:K if k != j]]   # column index of each theta entry
    for k in 1:K
        M[k, k] = 1.0                 # eta_A
        M[K + k, k] = 1.0             # eta_B = eta_A + delta
    end
    col_of = Dict{Int,Int}()
    c = K
    for k in 1:K
        k == j && continue
        c += 1
        col_of[k] = c
    end
    for k in 1:K
        M[K + k, col_of[k == j ? r : k]] += 1.0
    end
    M
end

function start(y)
    p = vec(sum(y; dims=1)) .+ 0.5
    log.(10 .* p ./ sum(p))
end

"""
    lrt(yA, yB; r=size(yA,2), threaded=true)

Full fit, then for every taxon j != r the constrained fit and the likelihood
ratio. Returns a NamedTuple with the full log-likelihood, and per taxon the
statistic, p-value, and a status: :ok, :not_converged, or :negative (the
constrained maximum above the full one beyond tolerance, which is refused).
"""
function lrt(yA, yB; r=size(yA, 2), threaded=true, pchisq1)
    K = size(yA, 2)
    full_theta0 = [start(yA); start(yB)]
    lf, thf, convf, _ = maximise(yA, yB, identity_map(K), full_theta0)
    etaA = thf[1:K]; etaB = thf[K+1:end]
    js = [j for j in 1:K if j != r]
    stat = fill(NaN, length(js)); status = fill(:ok, length(js)); iters = zeros(Int, length(js))
    work = function (idx)
        j = js[idx]
        M = constrained_map(K, j, r)
        delta = etaB .- etaA
        theta0 = [etaA; [delta[k] for k in 1:K if k != j]]
        lc, _, conv, it = maximise(yA, yB, M, theta0)
        iters[idx] = it
        lr = 2 * (lf - lc)
        if !conv
            status[idx] = :not_converged
        elseif lr < -1e-6 * max(1, abs(lf))
            status[idx] = :negative
        else
            stat[idx] = max(lr, 0.0)
        end
    end
    if threaded
        Threads.@threads for idx in eachindex(js); work(idx); end
    else
        for idx in eachindex(js); work(idx); end
    end
    pval = [isnan(s) ? NaN : pchisq1(s) for s in stat]
    (full_ll=lf, full_converged=convf, etaA, etaB, taxa=js, statistic=stat, pvalue=pval,
     status, iterations=iters)
end

end
