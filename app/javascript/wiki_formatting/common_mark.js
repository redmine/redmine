/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

import { enableListAutofill } from 'wiki_formatting/list_autofill'
import { enableSelectionIndent } from 'wiki_formatting/selection_indent'
import { enableTablePaste } from 'wiki_formatting/table_paste'

// CommonMark markup inserted by the wiki toolbar buttons.
// Each function receives the editor (the wiki-toolbar controller).

export function setup(field, options) {
  enableSelectionIndent(field, options)
  enableListAutofill(field, formatListLine, options)
  enableTablePaste(field, formatTable, options)
}

const heading = (level) => (editor) =>
  editor.wrapLines(`${'#'.repeat(level)} `, '', (text) => text.replace(/^#+\s+/, ''))

export default {
  strong: (editor) => editor.wrap('**'),
  em: (editor) => editor.wrap('*'),
  ins: (editor) => editor.wrap('<u>', '</u>'),
  del: (editor) => editor.wrap('~~'),
  code: (editor) => editor.wrap('`'),

  h1: heading(1),
  h2: heading(2),
  h3: heading(3),

  ul: (editor) => editor.replaceLines(/(\n|^)[#-]?\s*/g, '$1* '),
  ol: (editor) => editor.replaceLines(/(\n|^)[*-]?\s*/g, '$11. '),
  tl: (editor) => editor.replaceLines(/(\n|^)[*-]?\s*/g, '$1* [ ] '),

  bq: (editor) => editor.replaceLines(/(\n|^)( *)([^\n]*)/g, '$1> $2$3'),
  unbq: (editor) => editor.replaceLines(/(\n|^) *(> ?)?( *)([^\n]*)/g, '$1$3$4'),
  pre: (editor) => editor.wrapLines('```\n', '\n```'),
  precode: (editor, lang) => editor.wrapLines(`\`\`\` ${lang}\n`, '\n```\n'),
  table: (editor, cols, rows) => {
    const header = editor.columnNames(cols).map((name) => `${name} `)
    editor.wrapLines(`|${header.join('|')}|\n` + `|${'--|'.repeat(cols)}\n` + `|${'  |'.repeat(cols)}\n`.repeat(rows))
  },

  link: (editor) => editor.wrap('[[', ']]'),
  img: (editor) => editor.wrap('![](', ')')
}

// List autofill
// Example: '  * text'  → indent='  ', bullet='*', content='text' (or '+' or '-')
const bulletItemPattern = /^(?<indent>\s*)(?<bullet>[*+\-]) (?<content>.*)$/
// Example: '  1. text' → indent='  ', num='1', delimiter='.', content='text' (or ')')
const orderedItemPattern = /^(?<indent>\s*)(?<num>\d+)(?<delimiter>[.)]) (?<content>.*)$/
// Example: '[ ] Task' or '[x] Task' → taskContent='Task'
const taskAtStartPattern = /^\[[ x]\] (?<taskContent>.*)$/

function formatListLine(line) {
  const bulletMatch = line.match(bulletItemPattern)
  if (bulletMatch) {
    const { indent, bullet, content } = bulletMatch.groups
    const taskMatch = content.match(taskAtStartPattern)
    if (taskMatch) {
      return taskMatch.groups.taskContent === ''
        ? { action: 'remove' }
        : { action: 'insert', text: `${indent}${bullet} [ ] ` }
    }
    return content === ''
      ? { action: 'remove' }
      : { action: 'insert', text: `${indent}${bullet} ` }
  }

  const orderedMatch = line.match(orderedItemPattern)
  if (orderedMatch) {
    const { indent, num, delimiter, content } = orderedMatch.groups
    const next = `${Number(num) + 1}${delimiter}`
    const taskMatch = content.match(taskAtStartPattern)
    if (taskMatch) {
      return taskMatch.groups.taskContent === ''
        ? { action: 'remove' }
        : { action: 'insert', text: `${indent}${next} [ ] ` }
    }
    return content === ''
      ? { action: 'remove' }
      : { action: 'insert', text: `${indent}${next} ` }
  }

  return null
}

// Table paste
const formatCommonMarkCell = (cell) => cell.replaceAll('|', '\\|').replaceAll('\n', '<br>')
const formatCommonMarkRow = (row) => `| ${row.map(formatCommonMarkCell).join(' | ')} |`

function formatTable(rows) {
  const output = [
    formatCommonMarkRow(rows[0]),
    `| ${rows[0].map(() => '--').join(' | ')} |`
  ]

  for (let i = 1; i < rows.length; i++) {
    output.push(formatCommonMarkRow(rows[i]))
  }

  return output.join('\n')
}
