/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

function applyListAutofill(event, formatLine) {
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
      input.setRangeText('', lineStartPos, selectionStart, 'start')
      break
    case 'insert': {
      event.preventDefault()
      const insertText = '\n' + result.text
      const newValue = value.slice(0, selectionStart) + insertText + value.slice(selectionStart)
      const newCursor = selectionStart + insertText.length
      input.value = newValue
      input.setSelectionRange(newCursor, newCursor)
      break
    }
  }
}

export function enableListAutofill(field, formatLine, { signal } = {}) {
  field.addEventListener('beforeinput', (event) => {
    if (event.inputType === 'insertLineBreak') {
      applyListAutofill(event, formatLine)
    }
  }, { signal })
}
