# SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
# SPDX-License-Identifier: MPL-2.0

using Random, Statistics, Printf, LinearAlgebra
using Distributions: Dirichlet, Multinomial
using SpecialFunctions: erfc
include(joinpath(@__DIR__, "DMLRT.jl"))
using .DMLRT

pchisq1(x) = erfc(sqrt(x / 2))
function draw(rng, alpha, m)
    y = zeros(Int, length(m), length(alpha))
    for i in eachindex(m)
        y[i, :] = rand(rng, Multinomial(m[i], rand(rng, Dirichlet(alpha))))
    end
    y
end

# 1. Exact derivatives against central finite differences.
rng = MersenneTwister(1)
y = draw(rng, [40.0, 30, 20, 12, 8], rand(rng, 2000:6000, 6))
eta = log.([30.0, 25, 22, 10, 7])
_, g, H = DMLRT.group_terms(y, eta)
h = 1e-5
fd_g = [(DMLRT.group_terms(y, eta + h * I[1:5, k])[1] - DMLRT.group_terms(y, eta - h * I[1:5, k])[1]) / 2h for k in 1:5]
fd_H = hcat([(DMLRT.group_terms(y, eta + h * I[1:5, k])[2] - DMLRT.group_terms(y, eta - h * I[1:5, k])[2]) / 2h for k in 1:5]...)
@printf("derivatives: max rel grad err %.1e, max rel Hessian err %.1e\n",
    maximum(abs.(fd_g - g) ./ (abs.(g) .+ 1)), maximum(abs.(fd_H - H) ./ (abs.(H) .+ 1)))

# 2. Calibration under the null, and refusals.
alpha = [40.0, 30, 20, 12, 8, 5, 3, 2]
for nper in (6, 12)
    ps = Float64[]; refused = Dict(:not_converged => 0, :negative => 0); fullfail = 0
    for rep in 1:300
        rng = MersenneTwister(10_000 * nper + rep)
        yA = draw(rng, alpha, rand(rng, 2000:6000, nper)); yB = draw(rng, alpha, rand(rng, 2000:6000, nper))
        res = DMLRT.lrt(yA, yB; r=1, pchisq1)
        res.full_converged || (fullfail += 1)
        for (s, p) in zip(res.status, res.pvalue)
            s == :ok ? push!(ps, p) : (refused[s] += 1)
        end
    end
    @printf("%2d vs %2d: n_p=%d  P(p<.05)=%.3f  P(p<.01)=%.3f  full fits not converged %d  refused: not converged %d, negative %d\n",
        nper, nper, length(ps), mean(ps .< .05), mean(ps .< .01), fullfail, refused[:not_converged], refused[:negative])
end

# 3. Speed and robustness on wide tables (the shapes that diverged before).
println("threads: ", Threads.nthreads())
for K in (8, 32, 64, 128, 256)
    rng = MersenneTwister(3K)
    a = sort(rand(rng, K) .^ 2 .* 120 .+ 0.05; rev=true)
    yA = draw(rng, a, rand(rng, 2000:6000, 12)); yB = draw(rng, a, rand(rng, 2000:6000, 12))
    keep = vec(sum(yA; dims=1) .> 0) .& vec(sum(yB; dims=1) .> 0)
    yA, yB = yA[:, keep], yB[:, keep]
    DMLRT.lrt(yA[:, 1:3], yB[:, 1:3]; r=1, pchisq1)  # compile
    t1 = @elapsed r1 = DMLRT.lrt(yA, yB; r=1, threaded=false, pchisq1)
    tn = @elapsed rn = DMLRT.lrt(yA, yB; r=1, threaded=true, pchisq1)
    ok = count(==(:ok), r1.status)
    @printf("taxa %3d: serial %.2fs, %d threads %.2fs (%.1fx) | ok %d/%d, negative %d, not converged %d | median LR %.3f (chi2_1 0.455) | max iterations %d\n",
        size(yA, 2), t1, Threads.nthreads(), tn, t1 / tn, ok, length(r1.status),
        count(==(:negative), r1.status), count(==(:not_converged), r1.status),
        median(filter(!isnan, r1.statistic)), maximum(r1.iterations))
end
