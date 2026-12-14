/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */
import { Controller } from '@hotwired/stimulus'

const isMac = /mac|iphone|ipad/i.test(navigator.userAgentData?.platform || navigator.platform)

// Wiki toolbar rendered by app/views/wiki_toolbar/_toolbar.html.erb around
// its textarea (the field target).
//
// The markup inserted by each button is defined by the text formatter in
// app/javascript/wiki_formatting/<format>.js, which is loaded on connect.
export default class extends Controller {
  static targets = ['field', 'editor', 'preview', 'editTab', 'previewTab', 'toolbar']
  static values = {
    format: String,
    syntax: String,
    shortcuts: Object,
    previewUrl: String,
    helpUrl: String,
    // Only set by the deprecated wikitoolbar_for helper
    fieldId: String
  }

  // Editor whose preview was displayed last, switched back to edit mode
  // using the Ctrl/Cmd+Shift+P shortcut from outside of the textareas
  static lastPreviewed = null

  connect() {
    this.element.addEventListener('pointerdown', this.trackMenuButtonPress)
    if (!this.hasFieldTarget && this.hasFieldIdValue) this.adoptField()
    if (!this.hasFieldTarget) return

    this.fieldAbortController = new AbortController()
    const { signal } = this.fieldAbortController
    const syntax = this.syntaxValue || this.formatValue
    this.syntaxLoaded ??= Promise.all([
      import(`wiki_formatting/${syntax}`)
        .catch((error) => console.error(`Wiki toolbar syntax not found for ${syntax}`, error)),
      import('wiki_formatting/text_edit')
    ])
    this.syntaxLoaded.then(([module, textEdit]) => {
      if (signal.aborted) return
      this.textEdit = textEdit
      if (!module) return
      this.syntax = module.default
      module.setup?.(this.field, { signal })
    })
    this.addShortcutsToTitles()
  }

  disconnect() {
    this.element.removeEventListener('pointerdown', this.trackMenuButtonPress)
    this.fieldAbortController?.abort()
    this.fieldAbortController = null
    this.closeMenu()
    this.previewRequest?.abort()
    if (this.constructor.lastPreviewed === this) this.constructor.lastPreviewed = null
  }

  get field() {
    return this.fieldTarget
  }

  // Actions

  async apply({ params: { button } }) {
    await this.syntaxLoaded
    if (this.syntax?.[button]) {
      this.syntax[button](this)
    } else {
      this.dispatch('button', { detail: { button, format: this.formatValue, editor: this } })
    }
  }

  async insertPrecode({ params: { lang } }) {
    await this.syntaxLoaded
    this.syntax?.precode?.(this, String(lang))
  }

  async insertTable({ params: { cols, rows } }) {
    await this.syntaxLoaded
    this.syntax?.table?.(this, cols, rows)
  }

  insertMacro({ params: { name, args = true, block = false } }) {
    if (block) {
      const open = args ? `{{${name}()\n` : `{{${name}\n`
      this.wrapLines(open, '\n}}')
    } else if (args) {
      this.wrap(`{{${name}(`, ')}}')
    } else {
      this.wrap(`{{${name}}}`, '')
    }
  }

  help() {
    window.open(this.helpUrlValue, '', 'resizable=yes, location=no, width=300, height=640, menubar=no, status=no, scrollbars=yes')
  }

  shortcut(event) {
    if (!this.hasFieldTarget) return
    if (event.target !== this.field || event.shiftKey || event.altKey) return
    if (!(isMac ? event.metaKey : event.ctrlKey)) return

    const key = event.key.toLowerCase()
    if (Object.hasOwn(this.shortcutsValue, key)) {
      event.preventDefault()
      this.apply({ params: { button: this.shortcutsValue[key] } })
    }
  }

  // Preview

  edit() {
    if (!this.previewing) return

    this.previewRequest?.abort()
    this.previewTarget.classList.add('hidden')
    this.field.classList.remove('hidden')
    this.toolbarTarget.classList.remove('hidden')
    this.selectTab(this.editTabTarget, this.previewTabTarget)
    this.field.focus()
  }

  async preview() {
    if (this.previewing) return

    this.constructor.lastPreviewed = this
    this.previewTarget.style.minHeight = `${this.field.clientHeight}px`
    this.field.classList.add('hidden')
    this.toolbarTarget.classList.add('hidden')
    this.previewTarget.classList.remove('hidden')
    this.selectTab(this.previewTabTarget, this.editTabTarget)
    this.closeMenu()

    const html = await this.fetchPreview()
    if (html !== null) this.previewTarget.innerHTML = html
  }

  // Ctrl/Cmd+Shift+P previews the focused textarea, or switches the last
  // previewed one back to edit mode
  togglePreview(event) {
    if (!this.hasFieldTarget) return
    if (event.target === this.field) {
      event.preventDefault()
      this.preview()
    } else if (this.constructor.lastPreviewed === this && !event.target.closest?.('.wiki-toolbar-editor, .jstEditor')) {
      event.preventDefault()
      this.constructor.lastPreviewed = null
      this.edit()
    }
  }

  // Menus

  toggleMenu({ currentTarget, params, detail }) {
    // A press on the button of the open menu closes it, even though the
    // native light dismiss of popover="auto" may have already closed the
    // menu on pointerup, before this click
    const pressed = detail > 0 && this.pressedMenuButton === currentTarget
    this.pressedMenuButton = null
    const opened = pressed || this.menu?.dataset.name === params.menu
    this.closeMenu()
    if (opened) return

    const template = this.element.querySelector(`template[data-wiki-toolbar-menu="${params.menu}"]`)
    if (!template) return

    const menu = template.content.firstElementChild.cloneNode(true)
    this.menuButton = currentTarget
    this.menuButton.setAttribute('aria-expanded', 'true')
    this.menu = menu
    menu.dataset.name = params.menu
    menu.popover = 'auto'
    this.element.append(menu)
    menu.showPopover()
    this.positionMenu(currentTarget)

    // Cleans up once the browser has closed the menu (light dismiss or
    // Escape), unless the menu was already removed or replaced meanwhile
    menu.addEventListener('toggle', (event) => {
      if (event.newState === 'closed' && this.menu === menu) this.closeMenu()
    })
    // Closes the menu on Escape and moves the focus back to its button,
    // for menus provided by plugins too. Stops the propagation so that an
    // enclosing dialog is not closed as well.
    menu.addEventListener('keydown', (event) => {
      if (event.key !== 'Escape' || this.menu !== menu) return
      event.stopPropagation()
      this.closeMenu(event)
    })
    // Closes the menu when the focus moves out of it (e.g. using Tab). The
    // focus can move nowhere (relatedTarget is null) when pressing a menu
    // button in browsers that don't focus buttons on click.
    menu.addEventListener('focusout', ({ relatedTarget }) => {
      if (relatedTarget && !menu.contains(relatedTarget) && this.menu === menu) this.closeMenu()
    })
    this.repositionMenu = () => this.positionMenu(currentTarget)
    window.addEventListener('resize', this.repositionMenu)
    // A menu in the top layer follows the page scroll, but not the scroll
    // of the containers of the toolbar
    this.repositionMenuOnScroll = ({ target }) => {
      if (target !== document && target.contains?.(this.element)) this.repositionMenu()
    }
    window.addEventListener('scroll', this.repositionMenuOnScroll, { capture: true, passive: true })
    this.menu.querySelector('button')?.focus()
  }

  // Remembers whether a press started on the button of the open menu
  trackMenuButtonPress = ({ target }) => {
    this.pressedMenuButton = this.menuButton?.contains(target) ? this.menuButton : null
  }

  closeMenu(event) {
    if (!this.menu) return

    const menu = this.menu
    const button = this.menuButton
    this.menu = null
    this.menuButton = null
    window.removeEventListener('resize', this.repositionMenu)
    window.removeEventListener('scroll', this.repositionMenuOnScroll, { capture: true })
    this.repositionMenuOnScroll = null
    this.repositionMenu = null
    menu.remove()
    button?.setAttribute('aria-expanded', 'false')
    if (event?.type === 'keydown') button?.focus()
  }

  // Moves the focus between the buttons of the menu, which are not in the
  // tab sequence so that Tab moves the focus out of the menu
  navigateMenu(event) {
    if (!['ArrowDown', 'ArrowUp', 'ArrowRight', 'ArrowLeft', 'Home', 'End'].includes(event.key)) return

    const buttons = Array.from(this.menu.querySelectorAll('button'))
    const index = buttons.indexOf(document.activeElement)
    if (index === -1) return

    const cols = this.menu.querySelector('tr')?.querySelectorAll('button').length || 1
    // Left and Right only move the focus in a grid, not in a vertical menu
    if (cols === 1 && (event.key === 'ArrowLeft' || event.key === 'ArrowRight')) return

    event.preventDefault()
    let next
    if (event.key === 'Home' || event.key === 'End') {
      // First or last button of the row in a grid, of the menu otherwise
      const [first, last] = cols > 1
        ? [index - (index % cols), index - (index % cols) + cols - 1]
        : [0, buttons.length - 1]
      next = event.key === 'Home' ? first : last
    } else {
      const step = { ArrowRight: 1, ArrowLeft: -1, ArrowDown: cols, ArrowUp: -cols }[event.key]
      next = (index + step + buttons.length) % buttons.length
    }
    buttons[next]?.focus()
  }

  highlightTable({ target }) {
    const button = target.closest('button')
    if (!button) return

    const { wikiToolbarColsParam: cols, wikiToolbarRowsParam: rows } = button.dataset
    this.menu.querySelectorAll('button').forEach((cell) => {
      const selected = Number(cell.dataset.wikiToolbarColsParam) <= Number(cols) &&
        Number(cell.dataset.wikiToolbarRowsParam) <= Number(rows)
      cell.parentElement.classList.toggle('selected-cell', selected)
    })
  }

  // Editing helpers used by the text formatter syntaxes

  // Wraps the selection, e.g. wrap('**') or wrap('<u>', '</u>')
  wrap(prefix, suffix = prefix) {
    this.encloseSelection(prefix, suffix)
  }

  // Wraps the selected lines, optionally transforming them
  wrapLines(prefix, suffix = '', transform = (text) => text) {
    this.encloseLineSelection(prefix, suffix, transform)
  }

  // Replaces in the selected lines, e.g. to turn them into a list
  replaceLines(pattern, replacement) {
    this.wrapLines('', '', (text) => text.replace(/\r/g, '').replace(pattern, replacement))
  }

  columnNames(count) {
    return 'ABCDEFGHIJ'.slice(0, count).split('')
  }

  // Private

  // Moves the textarea into the toolbar (deprecated wikitoolbar_for helper)
  adoptField() {
    const field = document.getElementById(this.fieldIdValue)
    if (!field) return

    const hadFocus = document.activeElement === field
    field.setAttribute('data-wiki-toolbar-target', 'field')
    this.element.hidden = false
    // Moving the element reconnects the controller
    field.before(this.element)
    if ('moveBefore' in Element.prototype) {
      this.editorTarget.moveBefore(field, this.editorTarget.firstChild)
    } else {
      this.editorTarget.prepend(field)
    }
    if (hadFocus && document.activeElement !== field) field.focus()
  }

  get previewing() {
    return this.previewTabTarget.classList.contains('selected')
  }

  selectTab(selected, unselected) {
    selected.classList.add('selected')
    selected.setAttribute('aria-selected', 'true')
    unselected.classList.remove('selected')
    unselected.setAttribute('aria-selected', 'false')
  }

  // Returns the preview HTML, or null if the request failed or was aborted
  async fetchPreview() {
    this.previewRequest?.abort()
    const request = this.previewRequest = new AbortController()
    const body = new FormData()
    body.append('text', this.field.value)
    this.field.form?.querySelectorAll('.attachments_fields input, [data-preview-param]').forEach((input) => {
      if (input.name && input.value) body.append(input.name, input.value)
    })

    try {
      const response = await fetch(this.previewUrlValue, {
        method: 'POST',
        body: body,
        signal: request.signal,
        headers: {
          'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]')?.content,
          'X-Requested-With': 'XMLHttpRequest'
        }
      })
      if (response.ok) return await response.text()
    } catch (error) {
      if (error.name !== 'AbortError') console.error('Preview failed', error)
    }
    return null
  }

  addShortcutsToTitles() {
    if (!this.hasToolbarTarget) return
    this.toolbarTarget.querySelectorAll('[data-wiki-toolbar-shortcut]').forEach((button) => {
      const key = button.dataset.wikiToolbarShortcut.toUpperCase()
      button.title = `${button.textContent} (${isMac ? '⌘' : 'Ctrl+'}${key})`
    })
  }

  positionMenu(button) {
    const blockRect = this.element.getBoundingClientRect()
    const buttonRect = button.getBoundingClientRect()
    const viewportWidth = document.documentElement.clientWidth
    const viewportHeight = document.documentElement.clientHeight
    const menuWidth = this.menu.offsetWidth
    const menuHeight = this.menu.offsetHeight

    const blockLeft = blockRect.left + this.element.clientLeft
    const maxRight = Math.min(blockLeft + this.element.clientWidth, viewportWidth)
    const left = Math.max(blockLeft, Math.min(buttonRect.left, maxRight - menuWidth))
    const top = (buttonRect.bottom + menuHeight > viewportHeight && buttonRect.top >= menuHeight)
      ? buttonRect.top - menuHeight
      : buttonRect.bottom

    // The menu is in the top layer, positioned relative to the document
    this.menu.style.left = `${left + window.scrollX}px`
    this.menu.style.top = `${top + window.scrollY}px`
  }

  encloseSelection(prefix, suffix) {
    const field = this.field
    field.focus()

    let start = field.selectionStart
    let end = field.selectionEnd
    let sel = field.value.substring(start, end)
    const scrollPos = field.scrollTop

    if (start > 0 && /\S/.test(field.value.charAt(start - 1))) prefix = ` ${prefix}`
    if (/\S/.test(field.value.charAt(end))) suffix = `${suffix} `
    if (sel.endsWith(' ')) {
      // exclude ending space char, if any
      sel = sel.slice(0, -1)
      suffix = `${suffix} `
    }

    const subst = prefix + sel + suffix
    const caret = sel ? start + subst.length : start + prefix.length
    this.replaceRange(subst, start, end, caret, scrollPos)
  }

  encloseLineSelection(prefix, suffix, fn) {
    const field = this.field
    field.focus()

    const value = field.value
    let start = field.selectionStart
    let end = field.selectionEnd
    const scrollPos = field.scrollTop
    const emptySelection = start === end

    // go to the start and the end of the lines
    start = value.substring(0, start).replace(/[^\r\n]*$/, '').length
    end = value.length - value.substring(end).replace(/^[^\r\n]*/, '').length

    let sel = value.substring(start, end)
    if (sel.endsWith(' ')) {
      // exclude ending space char, if any
      sel = sel.slice(0, -1)
      suffix = `${suffix} `
    }

    const res = fn ? fn(sel) : sel
    const subst = prefix + res + suffix
    const caret = (sel || (!prefix && emptySelection)) ? start + subst.length : start + prefix.length
    this.replaceRange(subst, start, end, caret, scrollPos, { collapseSelection: true })
  }

  replaceRange(text, start, end, caret, scrollPos, { collapseSelection = false } = {}) {
    if (this.textEdit) {
      const edit = collapseSelection ? this.textEdit.rewriteRange : this.textEdit.replaceRange
      edit(this.field, text, start, end)
    } else {
      this.field.setRangeText(text, start, end, 'end')
      this.field.dispatchEvent(new Event('input', { bubbles: true }))
    }
    this.field.setSelectionRange(caret, caret)
    this.field.scrollTop = scrollPos
  }
}
