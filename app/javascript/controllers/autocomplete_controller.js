/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

import { Controller } from "@hotwired/stimulus"
import { get } from "@rails/request.js"

// Suggests values for a text field from a JSON endpoint that returns
// [{label: "...", value: "..."}, ...].
//
// Events dispatched on the field:
// * autocomplete:search - before each request; listeners may change
//   event.detail.params (URLSearchParams)
// * autocomplete:select - when a suggestion is chosen (event.detail.item);
//   cancel it to keep the field value unchanged
let listboxCount = 0

export default class extends Controller {
  static values = {
    url: String,
    multiple: Boolean,
    minLength: { type: Number, default: 2 },
    delay: { type: Number, default: 300 }
  }

  connect() {
    this.items = []
    this.activeIndex = -1
    this.listbox = this.buildListbox()
    document.body.appendChild(this.listbox)

    const field = this.element
    field.classList.add("autocomplete")
    field.setAttribute("autocomplete", "off")
    field.setAttribute("role", "combobox")
    field.setAttribute("aria-autocomplete", "list")
    field.setAttribute("aria-expanded", "false")
    field.setAttribute("aria-controls", this.listbox.id)

    this.handlers = {
      input: (event) => this.onInput(event),
      compositionend: () => this.scheduleSearch(),
      keydown: (event) => this.onKeydown(event),
      blur: () => this.close()
    }
    for (const [type, handler] of Object.entries(this.handlers)) {
      field.addEventListener(type, handler)
    }
  }

  disconnect() {
    for (const [type, handler] of Object.entries(this.handlers)) {
      this.element.removeEventListener(type, handler)
    }
    this.cancelSearch()
    this.listbox.remove()
  }

  buildListbox() {
    const listbox = document.createElement("ul")
    listbox.id = `autocomplete-listbox-${++listboxCount}`
    listbox.className = "autocomplete-listbox"
    listbox.setAttribute("role", "listbox")
    listbox.hidden = true
    // Keep the focus on the field while clicking a suggestion
    listbox.addEventListener("mousedown", (event) => event.preventDefault())
    listbox.addEventListener("click", (event) => {
      const option = event.target.closest('[role="option"]')
      if (option) this.select(Number(option.dataset.index))
    })
    listbox.addEventListener("mousemove", (event) => {
      const option = event.target.closest('[role="option"]')
      if (option) this.activate(Number(option.dataset.index))
    })
    return listbox
  }

  get term() {
    const value = this.element.value
    return this.multipleValue ? this.splitTerms(value).pop() : value
  }

  splitTerms(value) {
    return value.split(/,\s*/)
  }

  onInput(event) {
    if (event.isComposing) return

    this.scheduleSearch()
  }

  onKeydown(event) {
    if (event.isComposing || event.keyCode === 229) return

    switch (event.key) {
      case "ArrowDown":
      case "ArrowUp":
        event.preventDefault()
        if (this.isOpen) {
          this.move(event.key === "ArrowDown" ? 1 : -1)
        } else {
          this.search()
        }
        break
      case "Enter":
        if (this.isOpen && this.activeIndex >= 0) {
          event.preventDefault()
          this.select(this.activeIndex)
        }
        break
      case "Escape":
        if (this.isOpen) {
          event.preventDefault()
          this.close()
        }
        break
      case "Tab":
        this.close()
        break
    }
  }

  scheduleSearch() {
    this.cancelSearch()
    this.timer = setTimeout(() => this.search(), this.delayValue)
  }

  cancelSearch() {
    clearTimeout(this.timer)
    if (this.abortController) this.abortController.abort()
  }

  async search() {
    this.cancelSearch()
    const term = this.term
    if (term.length < this.minLengthValue) {
      this.close()
      return
    }

    const url = new URL(this.urlValue, window.location.origin)
    if (url.origin !== window.location.origin) {
      console.warn(`autocomplete: the request was not sent because the URL is on another origin: ${url}`)
      return
    }

    url.searchParams.set("term", term)
    this.dispatch("search", { detail: { params: url.searchParams } })

    const abortController = new AbortController()
    this.abortController = abortController
    this.element.classList.add("ajax-loading")
    try {
      const response = await get(url.toString(), { responseKind: "json", signal: abortController.signal })
      const results = response.ok ? await response.json : []
      this.open(results)
    } catch (error) {
      if (error.name !== "AbortError") throw error
    } finally {
      if (this.abortController === abortController) {
        this.element.classList.remove("ajax-loading")
      }
    }
  }

  open(results) {
    this.items = results.map((result) => typeof result === "object" ? result : { label: result, value: result })
    this.activeIndex = -1
    this.element.removeAttribute("aria-activedescendant")
    if (this.items.length === 0 || document.activeElement !== this.element) {
      this.close()
      return
    }

    this.listbox.replaceChildren(...this.items.map((item, index) => {
      const option = document.createElement("li")
      option.id = `${this.listbox.id}-${index}`
      option.dataset.index = index
      option.setAttribute("role", "option")
      option.setAttribute("aria-selected", "false")
      option.textContent = item.label ?? item.value
      return option
    }))
    this.listbox.hidden = false
    this.element.setAttribute("aria-expanded", "true")
    this.position()
  }

  close() {
    clearTimeout(this.timer)
    this.listbox.hidden = true
    this.activeIndex = -1
    this.element.setAttribute("aria-expanded", "false")
    this.element.removeAttribute("aria-activedescendant")
  }

  get isOpen() {
    return !this.listbox.hidden
  }

  // Shows the list below the field, or above it when it does not fit below
  position() {
    const field = this.element.getBoundingClientRect()
    const style = this.listbox.style
    style.minWidth = `${field.width}px`
    style.left = `${field.left + window.scrollX}px`

    const height = this.listbox.offsetHeight
    const spaceBelow = window.innerHeight - field.bottom
    const top = (height > spaceBelow && field.top > spaceBelow) ? field.top - height : field.bottom
    style.top = `${top + window.scrollY}px`
  }

  // Moving past either end deactivates the options, as jQuery UI did
  move(step) {
    let index = this.activeIndex + step
    if (index < -1) index = this.items.length - 1
    if (index >= this.items.length) index = -1
    this.activate(index)
  }

  activate(index) {
    if (index === this.activeIndex) return

    const options = this.listbox.children
    if (this.activeIndex >= 0) options[this.activeIndex].setAttribute("aria-selected", "false")
    this.activeIndex = index
    if (index < 0 || index >= options.length) {
      this.activeIndex = -1
      this.element.removeAttribute("aria-activedescendant")
      return
    }

    const option = options[index]
    option.setAttribute("aria-selected", "true")
    option.scrollIntoView({ block: "nearest" })
    this.element.setAttribute("aria-activedescendant", option.id)
  }

  select(index) {
    const item = this.items[index]
    this.close()
    const event = this.dispatch("select", { detail: { item }, cancelable: true })
    if (event.defaultPrevented) return

    if (this.multipleValue) {
      const terms = this.splitTerms(this.element.value)
      terms.pop()
      terms.push(item.value, "")
      this.element.value = terms.join(", ")
    } else {
      this.element.value = item.value
    }
  }
}
