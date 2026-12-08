<!--
SPDX-License-Identifier: CC-BY-SA-4.0
SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
-->

# Handover, 8 December 2026: upstream PRs 68 and 71

This note covers the review work on two pull requests in the upstream
repository, JoshuaJewell/MetaManifold-WebUI. It describes those PR branches,
not this fork's `main`: none of the code or proofs below is on `main`.

## State

| Upstream PR | Head | CI | Waits on |
|---|---|---|---|
| [JoshuaJewell/MetaManifold-WebUI#68](https://github.com/JoshuaJewell/MetaManifold-WebUI/pull/68), recoverable SSH stages | `cd6439f` | CI #223 passed | review, then Joshua's merge |
| [JoshuaJewell/MetaManifold-WebUI#71](https://github.com/JoshuaJewell/MetaManifold-WebUI/pull/71), multinomial and Dirichlet-multinomial | `e115c07` | CI #224 passed | Joshua's decision on the closed-form multinomial, review, then merge |

Both heads are GitHub's squash merges of this fork's follow-up PRs
[metadatastician/MetaManifold-WebUI#355](https://github.com/metadatastician/MetaManifold-WebUI/pull/355)
(into `fix/66-resumable-ssh-stages`) and
[metadatastician/MetaManifold-WebUI#356](https://github.com/metadatastician/MetaManifold-WebUI/pull/356)
(into `upstream/issue-22-mglm`). Both commits are signed and show as
Verified. The upstream CI results were read from the signed-out checks page,
which shows the overall run but not each job.

## What changed

**PR 68.** Two of Codex's nine review findings still reproduced on the
production path, and the worker refinement found a third defect:

- an interrupt that a stage probe rewrapped as another error requested no
  remote cancel;
- cancellation authenticated a second time, because the SSH master was closed
  before the interrupt handler ran;
- reclaiming a superseded attempt deleted its directory without taking
  `run.lock`.

All three are fixed, each with a regression test that fails on the old code.
The proofs gained two modules, `RemoteWorker` and `RemoteRecovery`, and
`RemoteExecution` gained phase coherence, no relaunch of a success, and freedom
from wedged states. Three of its earlier theorems held by definition; they are
now stated with real content under the same names.

**PR 71.** The `multinomial` method failed on every two-taxon composition,
because MGLM cannot fit a one-column response. The method now uses its closed
form: each group's maximum-likelihood composition is its pooled proportions.
It also reports Pearson's goodness-of-fit test, because on overdispersed
counts its Wald test rejected a true null about three times in four. The
`Compositional` proof module covers the separation check, the reference taxon
and the Dirichlet-multinomial variance factor.

## Waiting on the owner

1. **The note for Joshua on #71 or issue #22.** It compares the closed form
   with MGLM and is drafted but not posted; the owner posts it. It is needed
   because the closed form departs from the method ruled on issue #22.
2. **`@codex review` on #68 and #71** once the Codex usage limit resets. No
   automated review of either current head has completed.
3. **The next session's source repository.** Start it with
   JoshuaJewell/MetaManifold-WebUI, so the upstream PRs' checks and threads are
   readable through the API. A session cannot hold it alongside this fork,
   because both check out to the same directory name.
4. **Joshua's merge of #68 and #71.**

## Experiment kept on this branch

`experiments/dm-lrt/` records a negative result. A likelihood-ratio test of
the Dirichlet-multinomial contrast calibrated no better than Wald: with
converged fits the two rejected a true null equally often (0.046–0.054
against 0.047–0.053 at 12 vs 12 samples). It is not proposed for #71. Its
README has the numbers and the fitter.

## Next step

Once Joshua rules on the multinomial, either keep #71 as it is or return it to
MGLM, keeping the two-taxon binomial fallback and the overdispersion check.
