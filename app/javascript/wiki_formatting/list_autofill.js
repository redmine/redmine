/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

import { replaceRange, rewriteRange } from 'wiki_formatting/text_edit'

function applyListAutofill(event, formatLine, { signal } = {}) {
  const input = event.currentTarget
  const { selectionStart, value } = input

  const beforeCursor = value.slice(0, selectionStart)
  const lines = beforeCursor.split('\n')
  const currentLine = lines[lines.length - 1]
  const lineStartPos = beforeCursor.lastIndexOf('\n') + 1

  const result = formatLine(currentLine)
  if (!result) return

  switch (result.action) {
    case 'remove':
      event.preventDefault()
      rewriteRange(input, '', lineStartPos, selectionStart)
      break
    case 'insert': {
      // Let the native line break run so the browser records it in the undo
      // stack and scrolls the caret into view, then insert the list marker.
      const onInput = (inputEvent) => {
        if (inputEvent.inputType !== 'insertLineBreak') return
        replaceRange(input, result.text)
      }
      input.addEventListener('input', onInput, { once: true, signal })
      setTimeout(() => input.removeEventListener('input', onInput), 0)
      break
    }
  }
}

export function enableListAutofill(field, formatLine, { signal } = {}) {
  field.addEventListener('beforeinput', (event) => {
    if (!event.defaultPrevented && event.inputType === 'insertLineBreak') {
      applyListAutofill(event, formatLine, { signal })
    }
  }, { signal })
}
