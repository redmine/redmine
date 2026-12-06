/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

// Replaces [start, end) in a textarea/input while preserving the browser's
// native undo/redo history via execCommand, falling back to setRangeText where
// execCommand is unavailable or fails.
export function replaceRange(field, text, start = field.selectionStart, end = field.selectionEnd) {
  if (field.value.slice(start, end) === text) return false

  let executed = false
  if (document.activeElement === field && typeof document.execCommand === 'function') {
    field.setSelectionRange(start, end)
    try {
      executed = text.length > 0
        ? document.execCommand('insertText', false, text)
        : document.execCommand('delete')
    } catch {
      executed = false
    }
  }

  if (!executed) {
    field.setRangeText(text, start, end, 'end')
    field.dispatchEvent(new Event('input', { bubbles: true }))
  }

  return true
}
