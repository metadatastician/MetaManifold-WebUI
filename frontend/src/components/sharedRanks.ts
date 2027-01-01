// SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
// SPDX-License-Identifier: MPL-2.0

import type { ComparisonRunSpec } from '../api/types'
import { uniqueRuns } from '../api/types'

/**
 * The taxonomy ranks offered by every run, in the first run's order. Check
 * individual subgroups when a filtered table can omit their sample columns.
 * Rejects when any run's ranks cannot be read: a failed request must not read
 * as "no rank shared by the selected runs".
 */
export async function sharedRanks(
  runs: ComparisonRunSpec[],
  ranksOf: (run: ComparisonRunSpec) => Promise<string[]>,
  scope: 'run' | 'condition' = 'run',
): Promise<string[]> {
  const results = await Promise.all((scope === 'condition' ? runs : uniqueRuns(runs)).map(ranksOf))
  return results.reduce<string[]>((acc, cur) => acc.filter(r => cur.includes(r)), results[0] ?? [])
}
