<!-- SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk> -->
<!-- SPDX-License-Identifier: CC-BY-SA-4.0 -->

# Dirichlet-multinomial likelihood-ratio test: a negative result

This is an experiment, kept for the evidence. Nothing in the application uses
it, and it is not proposed for JoshuaJewell/MetaManifold-WebUI#71.

The question was whether a likelihood-ratio test of the two-group contrast
`log(alpha_Bj / alpha_Br) - log(alpha_Aj / alpha_Ar) = 0` would calibrate better
than the Wald test that `dirichlet_multinomial` reports.

**It does not.** With fits that genuinely converge, the likelihood-ratio and
Wald tests reject a true null equally often in every setting tried.

## Results

Type-I error at 0.05 on simulated null data (the same datasets and fits for
both tests; `wide.jl`):

| Setting | Likelihood ratio | Wald |
|---|---|---|
| 8 taxa, 12 vs 12 samples | 0.046 | 0.047 |
| 32 taxa, 12 vs 12 | 0.051 | 0.050 |
| 63 taxa, 12 vs 12 | 0.054 | 0.053 |
| 63 taxa, 40 vs 40 | 0.039 | 0.039 |

For one 8-taxon, high-concentration composition (alpha = 40, 30, 20, 12, 8, 5,
3, 2), the likelihood-ratio test rejected 0.070 at 6 vs 6 and 0.067 at 12 vs 12
(`run.jl`). The application's Wald test was measured at 0.063–0.071 on that
same composition in an earlier experiment (not in this directory). The small
excess is a small-sample effect shared by both tests, not one the test choice
fixes.

An earlier comparison showed the likelihood-ratio test at 0.056 against Wald's
0.076 (`dm_lrt.R`). That came from R's `optim` stopping the constrained fits
early, which shrinks the statistic, and from Wald's curvature being estimated
numerically. It does not stand.

## The fitter

`DMLRT.jl` fits the full and each constrained model with a Levenberg-damped
Newton ascent on exact derivatives (digamma and trigamma terms). Steps are
taken only if they raise the log-likelihood and keep every |log alpha| at or
below 30. A statistic below zero beyond tolerance is refused, not clipped.

- **Correct:** its gradient and Hessian match central finite differences to
  1.3e-7 and 4.5e-10 (`run.jl`).
- **Stable:** across 600 null datasets and tables of up to 244 taxa, no fit
  diverged, failed to converge or gave a negative statistic. An optimiser
  using numerical gradients did diverge on some fits at 32 and 64 taxa
  (`lrt_grad_bench.R`).
- **Fast:** at 123 taxa, the 122 constrained fits took 1.6 s, against 539 s
  for R's `optim` with numerical gradients and 9.6 s with the exact gradient
  (`lrt_bench.R`, `lrt_grad_bench.R`).

`mglm_optimality.R` confirms that MGLM's own Dirichlet-multinomial fit is at
the true maximum: polishing it with the exact gradient raised the
log-likelihood by at most 1.4e-4.

## If this is picked up again

- **The test choice is not the lever.** A parametric bootstrap of the Wald
  statistic would address the small-sample excess, and this fitter makes that
  affordable.
- **Each Newton step could be linear in the taxa.** Each group's Hessian in
  log alpha is a diagonal plus a rank-one term, so the step could be solved
  without a dense factorisation.

## Running

```sh
cd experiments/dm-lrt
julia --project=. -e 'import Pkg; Pkg.instantiate()'
julia --project=. -t 4 run.jl
julia --project=. -t 4 wide.jl
```

The R scripts need MGLM 0.2.3, as pinned in `renv.lock`.
