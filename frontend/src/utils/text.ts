// SPDX-FileCopyrightText: 2026 Joshua Benjamin Jewell
// SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
// SPDX-License-Identifier: MPL-2.0

/**
 * Turn the contents of a multi-line textarea into a list of values: one per
 * line, trimmed, with blank lines dropped. The shape every "paste a list
 * freely" field in the app expects.
 */
export function splitLines(text: string): string[] {
  return text.split('\n').map(v => v.trim()).filter(v => v.length > 0)
}

/**
 * Match the innermost opener first. After dropping the inner tag in
 * `<scr<script>ipt>`, the outer opener still matches the final `>`.
 * This measures chart labels only. It provides no HTML sanitisation.
 */
function chartText(text: string, keepBreaks: boolean): string {
  const output: string[] = []
  const open: number[] = []
  for (const ch of text) {
    if (ch === '<') open.push(output.length)
    if (ch === '>' && open.length) {
      const start = open.pop()!
      if (output.length > start + 1) {
        const lineBreak = keepBreaks && /^br\s*\/?$/i.test(output.slice(start + 1).join(''))
        output.length = start
        if (lineBreak) output.push('<br>')
        continue
      }
    }
    output.push(ch)
  }
  return output.join('')
}

export function stripHtmlTags(text: string): string {
  return chartText(text, false)
}

/** As stripHtmlTags, but keep `<br>` line breaks for measurement. */
export function stripHtmlTagsExceptBr(text: string): string {
  return chartText(text, true)
}

/** Remove bold markers to a fixpoint, for measuring header text. */
export function stripBoldTags(text: string): string {
  let stripped = text
  let previous = ''
  do {
    previous = stripped
    stripped = stripped.replace(/<b>|<\/b>/g, '')
  } while (stripped !== previous)
  return stripped
}
