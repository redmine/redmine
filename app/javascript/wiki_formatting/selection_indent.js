/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

import { replaceRange } from 'wiki_formatting/text_edit'

function indentLine(line, spaces) {
  return ' '.repeat(spaces) + line
}

function unindentLine(line, spaces) {
  const currentIndent = line.match(/^( *)/)[1].length
  const remove = Math.min(spaces, currentIndent)
  return line.slice(remove)
}

function indentSelection(event, spaces = 2) {
  const input = event.currentTarget
  const { selectionStart, selectionEnd, value } = input
  if (selectionStart === selectionEnd) return

  const start = value.lastIndexOf('\n', selectionStart - 1) + 1
  const adjustedSelectionEnd = value[selectionEnd - 1] === '\n' ? selectionEnd - 1 : selectionEnd
  const end = value.indexOf('\n', adjustedSelectionEnd)
  const endPos = end === -1 ? value.length : end
  const selectedText = value.slice(start, endPos)
  const lines = selectedText.split('\n')

  event.preventDefault()

  const newLines = event.shiftKey
    ? lines.map(line => unindentLine(line, spaces))
    : lines.map(line => indentLine(line, spaces))

  const newText = newLines.join('\n')
  if (newText === selectedText) return

  const scrollPos = input.scrollTop
  replaceRange(input, newText, start, endPos)
  input.setSelectionRange(
    Math.max(start, selectionStart + newLines[0].length - lines[0].length),
    selectionEnd + newText.length - selectedText.length
  )
  input.scrollTop = scrollPos
}

export function enableSelectionIndent(field, { signal, spaces = 2 } = {}) {
  field.addEventListener('keydown', (event) => {
    if (event.key === 'Tab' && !event.ctrlKey && !event.altKey && !event.metaKey) {
      indentSelection(event, spaces)
    }
  }, { signal })
}
