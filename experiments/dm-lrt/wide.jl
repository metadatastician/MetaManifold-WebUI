# SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
# SPDX-License-Identifier: MPL-2.0

using Random, Statistics, Printf, LinearAlgebra
using Distributions: Dirichlet, Multinomial
using SpecialFunctions: erfc
include(joinpath(@__DIR__, "DMLRT.jl")); using .DMLRT
BLAS.set_num_threads(1)
pchisq1(x) = erfc(sqrt(x / 2))
draw(rng, alpha, m) = permutedims(hcat([rand(rng, Multinomial(mi, rand(rng, Dirichlet(alpha)))) for mi in m]...))
for (K, nper, reps) in ((8, 12, 200), (32, 12, 40), (63, 12, 20), (63, 40, 10))
    lr = Float64[]; wald = Float64[]
    for rep in 1:reps
        rng = MersenneTwister(77K + rep)
        a = sort(rand(MersenneTwister(K), K) .^ 2 .* 120 .+ 0.05; rev=true)
        yA = draw(rng, a, rand(rng, 2000:6000, nper)); yB = draw(rng, a, rand(rng, 2000:6000, nper))
        keep = vec(sum(yA; dims=1) .> 0) .& vec(sum(yB; dims=1) .> 0); yA, yB = yA[:, keep], yB[:, keep]
        k = size(yA, 2)
        res = DMLRT.lrt(yA, yB; r=1, threaded=true, pchisq1)
        append!(lr, res.pvalue)
        # Wald from the same full fit: contrast (etaB_j - etaA_j) - (etaB_r - etaA_r).
        _, _, H = DMLRT.total(yA, yB, DMLRT.identity_map(k), [res.etaA; res.etaB])
        V = inv(Symmetric(-H))
        for j in res.taxa
            c = zeros(2k); c[k + j] += 1; c[j] -= 1; c[k + 1] -= 1; c[1] += 1
            est = dot(c, [res.etaA; res.etaB]); se = sqrt(dot(c, V * c))
            push!(wald, erfc(abs(est / se) / sqrt(2)))
        end
    end
    @printf("taxa %2d, %2d vs %2d: %4d tests | LRT P(p<.05)=%.3f | Wald P(p<.05)=%.3f\n",
            K, nper, nper, length(lr), mean(lr .< .05), mean(wald .< .05))
end
