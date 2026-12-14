import { Controller } from '@hotwired/stimulus'

class ListAutofillHandler {
  constructor(inputElement, format) {
    this.input = inputElement
    this.format = format
  }

  run(event) {
    const { selectionStart, value } = this.input

    const beforeCursor = value.slice(0, selectionStart)
    const lines = beforeCursor.split("\n")
    const currentLine = lines[lines.length - 1]
    const lineStartPos = beforeCursor.lastIndexOf("\n") + 1

    let formatter
    switch (this.format) {
      case 'common_mark':
        formatter = new CommonMarkListFormatter()
        break
      case 'textile':
        formatter = new TextileListFormatter()
        break
      default:
        return
    }

    const result = formatter.format(currentLine)

    if (!result) return

    switch (result.action) {
      case 'remove':
        event.preventDefault()
        this.deleteRange(lineStartPos, selectionStart)
        break
      case 'insert': {
        // Let the native line break run so the browser records it in the undo
        // stack and scrolls the caret into view, then insert the list marker.
        const onInput = (inputEvent) => {
          if (inputEvent.inputType !== 'insertLineBreak') return
          this.insertText(result.text)
        }
        this.input.addEventListener('input', onInput, { once: true })
        setTimeout(() => this.input.removeEventListener('input', onInput), 0)
        break
      }
      default:
        return
    }
  }

  insertText(text) {
    if (!text) return
    const { selectionStart, selectionEnd } = this.input

    let executed = false
    if (document.activeElement === this.input && typeof document.execCommand === 'function') {
      try {
        executed = document.execCommand('insertText', false, text)
      } catch {
        executed = false
      }
    }

    if (!executed) {
      this.input.setRangeText(text, selectionStart, selectionEnd, 'end')
      this.input.dispatchEvent(new Event('input', { bubbles: true }))
    }
  }

  // Deletes [start, end) with the caret collapsed throughout so browsers on X11
  // do not publish the deleted marker to the primary (middle-click) selection.
  deleteRange(start, end) {
    if (start >= end) return
    const origLen = this.input.value.length

    let executed = false
    if (document.activeElement === this.input && typeof document.execCommand === 'function') {
      this.input.setSelectionRange(end, end)
      executed = true
      while (this.input.selectionStart > start) {
        const prev = this.input.selectionStart
        try {
          if (!document.execCommand('delete') || this.input.selectionStart >= prev) {
            executed = false
            break
          }
        } catch {
          executed = false
          break
        }
      }
    }

    if (!executed) {
      const currentEnd = end + (this.input.value.length - origLen)
      this.input.setRangeText('', start, currentEnd, 'end')
      this.input.dispatchEvent(new Event('input', { bubbles: true }))
    }
  }
}

class CommonMarkListFormatter {
  // Example: '  * text'  → indent='  ', bullet='*', content='text' (or '+' or '-')
  #bulletItemPattern  = /^(?<indent>\s*)(?<bullet>[*+\-]) (?<content>.*)$/;
  // Example: '  1. text' → indent='  ', num='1', delimiter='.', content='text' (or ')')
  #orderedItemPattern = /^(?<indent>\s*)(?<num>\d+)(?<delimiter>[.)]) (?<content>.*)$/;
  // Example: '[ ] Task'  → taskContent='Task'
  //          '[x] Task'  → taskContent='Task'
  #taskAtStartPattern = /^\[[ x]\] (?<taskContent>.*)$/;

  format(line) {
    const bulletMatch = line.match(this.#bulletItemPattern);
    if (bulletMatch) {
      return (
        this.#formatBulletTask(bulletMatch.groups) ||
        this.#formatBulletList(bulletMatch.groups)
      );
    }

    const orderedMatch = line.match(this.#orderedItemPattern);
    if (orderedMatch) {
      return (
        this.#formatOrderedTask(orderedMatch.groups) ||
        this.#formatOrderedList(orderedMatch.groups)
      );
    }
  }

  // '- [ ] Task' or '* [ ] Task' or '+ [ ] Task'
  #formatBulletTask({ indent, bullet, content }) {
    const m = content.match(this.#taskAtStartPattern);
    if (!m) return null;
    const taskContent = m.groups.taskContent;

    return taskContent === ''
      ? { action: 'remove' }
      : { action: 'insert', text: `${indent}${bullet} [ ] ` };
  }

  // '- Item' or '* Item' or '+ Item'
  #formatBulletList({ indent, bullet, content }) {
    return content === ''
      ? { action: 'remove' }
      : { action: 'insert', text: `${indent}${bullet} ` };
  }

  // '1. [ ] Task' or '1) [ ] Task'
  #formatOrderedTask({ indent, num, delimiter, content }) {
    const m = content.match(this.#taskAtStartPattern);
    if (!m) return null;
    const taskContent = m.groups.taskContent;

    const next = `${Number(num) + 1}${delimiter}`;
    return taskContent === ''
      ? { action: 'remove' }
      : { action: 'insert', text: `${indent}${next} [ ] ` };
  }

  // '1. Item' or '1) Item'
  #formatOrderedList({ indent, num, delimiter, content }) {
    const next = `${Number(num) + 1}${delimiter}`;
    return content === ''
      ? { action: 'remove' }
      : { action: 'insert', text: `${indent}${next} ` };
  }
}

class TextileListFormatter {
  format(line) {
    // Examples:
    // '# ordered text'            → marker='#',  content='ordered text'
    // '## nested ordered text'    → marker='##', content='nested ordered text'
    // '* unordered text'          → marker='*',  content='unordered text'
    // '** nested unordered text'  → marker='**', content='nested unordered text'
    const match = line.match(/^(?<marker>[*#]+) (?<content>.*)$/);
    if (!match) return null

    const { marker, content } = match.groups;
    return content === ''
      ? { action: 'remove' }
      : { action: 'insert', text: `${marker} ` };
  }
}

export default class extends Controller {
  handleBeforeInput(event) {
    if (event.defaultPrevented || event.inputType != 'insertLineBreak') return

    const format = event.params.textFormatting
    new ListAutofillHandler(event.currentTarget, format).run(event)
  }
}
