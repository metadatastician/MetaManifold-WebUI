// SPDX-FileCopyrightText: 2026 Joshua Benjamin Jewell
// SPDX-FileCopyrightText: 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
// SPDX-License-Identifier: MPL-2.0

import { describe, expect, test } from 'bun:test'
import { stripBoldTags, stripHtmlTags, stripHtmlTagsExceptBr } from './text'

describe('stripHtmlTags', () => {
  test('removes nested markup to a fixpoint', () => {
    expect(stripHtmlTags('<scr<script>ipt>alert(1)</script>')).toBe('alert(1)')
    expect(stripHtmlTags('<b>Genus</b> <i>species</i>')).toBe('Genus species')
  })
  test('keeps unmatched comparison signs and handles deeply nested labels', () => {
    expect(stripHtmlTags('p < 0.05 <b>菌</b>')).toBe('p < 0.05 菌')
    expect(stripHtmlTags('x > 2')).toBe('x > 2')
    expect(stripHtmlTags('<x'.repeat(10000) + '>'.repeat(10000) + 'end')).toBe('end')
  })
})

describe('stripHtmlTagsExceptBr', () => {
  test('keeps line breaks while removing nested markup', () => {
    expect(stripHtmlTagsExceptBr('<b>A</b><br><scr<script>ipt>B')).toBe('A<br>B')
  })
  test('normalises only line breaks for the chart width calculation', () => {
    expect(stripHtmlTagsExceptBr('A<BR/>B<br />C<branch>D')).toBe('A<br>B<br>CD')
    expect(stripHtmlTags('A<br>B')).toBe('AB')
  })
})

describe('stripBoldTags', () => {
  test('removes nested bold markers to a fixpoint', () => {
    expect(stripBoldTags('<b><b>A</b></b>')).toBe('A')
  })
})
