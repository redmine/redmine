/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

function htmlFromClipboard(event) {
  const clipboardData = event.clipboardData
  if (!clipboardData) return null

  return clipboardData.getData('text/html') || null
}

function extractTable(html) {
  const doc = new DOMParser().parseFromString(html.replace(/\r?\n/g, ''), 'text/html')
  if (!doc.body) return null

  const tables = doc.body.querySelectorAll('table')
  if (tables.length !== 1) return null

  const clone = doc.body.cloneNode(true)
  // Ignore metadata elements and confirm that nothing remains outside the table.
  clone.querySelectorAll('meta, style, link, title, table').forEach(element => element.remove())

  return clone.textContent.trim() === '' ? tables[0] : null
}

function extractCellText(cell) {
  const clone = cell.cloneNode(true)

  // Treat <br> as an in-cell line break and keep it as an internal newline
  // so each formatter can render it appropriately.
  clone.querySelectorAll('br').forEach(br => {
    br.replaceWith('\n')
  })

  return clone.textContent
}

function buildTableData(table) {
  const rows = []
  table.querySelectorAll('tr').forEach(tr => {
    const cells = []
    tr.querySelectorAll('td, th').forEach(cell => {
      cells.push(extractCellText(cell).trim())
    })
    if (cells.length > 0) {
      rows.push(cells)
    }
  })

  if (rows.length < 2) return null

  const maxColumns = rows.reduce((currentMax, row) => Math.max(currentMax, row.length), 0)
  if (maxColumns < 2) return null

  rows.forEach(row => {
    while (row.length < maxColumns) {
      row.push('')
    }
  })

  return rows
}

function insertTextAtCursor(input, text) {
  const { selectionStart, selectionEnd } = input
  const replacement = `${text}\n\n`

  input.setRangeText(replacement, selectionStart, selectionEnd, 'end')
  const newCursorPos = selectionStart + replacement.length
  input.setSelectionRange(newCursorPos, newCursorPos)

  input.dispatchEvent(new Event('input', { bubbles: true }))
}

function handleTablePaste(event, formatTable) {
  const html = htmlFromClipboard(event)
  if (!html) return

  // Extract the table only when the pasted HTML consists of a single table.
  const table = extractTable(html)
  if (!table) return

  const tableData = buildTableData(table)
  if (!tableData) return

  const formattedTable = formatTable(tableData)
  if (!formattedTable) return

  event.preventDefault()
  insertTextAtCursor(event.currentTarget, formattedTable)
}

export function enableTablePaste(field, formatTable, { signal } = {}) {
  field.addEventListener('paste', (event) => {
    handleTablePaste(event, formatTable)
  }, { signal })
}
