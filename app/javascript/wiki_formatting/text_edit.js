/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

function canExecCommand(field) {
  return document.activeElement === field && typeof document.execCommand === 'function'
}

function execInsert(text) {
  if (!text) return true
  try {
    return document.execCommand('insertText', false, text)
  } catch {
    return false
  }
}

function execDeleteRange(field, start, end) {
  field.setSelectionRange(end, end)
  while (field.selectionStart > start) {
    const prev = field.selectionStart
    try {
      if (!document.execCommand('delete') || field.selectionStart >= prev) return false
    } catch {
      return false
    }
  }
  return true
}

function fallbackReplace(field, text, start, end) {
  field.setRangeText(text, start, end, 'end')
  field.dispatchEvent(new Event('input', { bubbles: true }))
}

// Replaces [start, end) in a textarea/input while preserving the browser's
// native undo/redo history via execCommand, falling back to setRangeText where
// execCommand is unavailable or fails.
export function replaceRange(field, text, start = field.selectionStart, end = field.selectionEnd) {
  if (field.value.slice(start, end) === text) return false

  let executed = false
  if (canExecCommand(field)) {
    field.setSelectionRange(start, end)
    try {
      executed = text.length > 0
        ? document.execCommand('insertText', false, text)
        : document.execCommand('delete')
    } catch {
      executed = false
    }
  }

  if (!executed) fallbackReplace(field, text, start, end)

  return true
}

// Like replaceRange, but keeps the selection collapsed throughout so browsers
// on X11 do not publish [start, end) to the primary (middle-click) selection.
export function rewriteRange(field, text, start = field.selectionStart, end = field.selectionEnd) {
  if (field.selectionStart === start && field.selectionEnd === end) {
    return replaceRange(field, text, start, end)
  }

  const oldText = field.value.slice(start, end)
  if (oldText === text) return false

  const origLen = field.value.length

  if (canExecCommand(field)) {
    const minLen = Math.min(oldText.length, text.length)
    let prefixLen = 0
    while (prefixLen < minLen && oldText[prefixLen] === text[prefixLen]) prefixLen++
    if (prefixLen > 0 && oldText.charCodeAt(prefixLen) >= 0xDC00 && oldText.charCodeAt(prefixLen) <= 0xDFFF) {
      prefixLen--
    }

    let suffixLen = 0
    while (suffixLen < minLen - prefixLen &&
           oldText[oldText.length - 1 - suffixLen] === text[text.length - 1 - suffixLen]) {
      suffixLen++
    }
    if (suffixLen > 0) {
      const prevCode = oldText.charCodeAt(oldText.length - suffixLen - 1)
      if (prevCode >= 0xD800 && prevCode <= 0xDBFF) suffixLen--
    }

    const editStart = start + prefixLen
    const editEnd = end - suffixLen
    const oldMid = oldText.slice(prefixLen, oldText.length - suffixLen)
    const newMid = text.slice(prefixLen, text.length - suffixLen)

    const keepIdx = oldMid.length > 0 && newMid.length > 0 ? newMid.indexOf(oldMid) : -1
    if (keepIdx !== -1) {
      const before = newMid.slice(0, keepIdx)
      const after = newMid.slice(keepIdx + oldMid.length)
      field.setSelectionRange(editStart, editStart)
      if (execInsert(before)) {
        const afterPos = editEnd + before.length
        field.setSelectionRange(afterPos, afterPos)
        if (execInsert(after)) return true
      }
    } else if (execDeleteRange(field, editStart, editEnd)) {
      field.setSelectionRange(editStart, editStart)
      if (execInsert(newMid)) return true
    }
  }

  fallbackReplace(field, text, start, end + (field.value.length - origLen))
  return true
}
