import { Controller } from "@hotwired/stimulus"

const COLUMN_WIDTH_STORE_KEY = "redmine-gantt-column-width"

class ColumnWidthStore {
  constructor(key) {
    this.key = key
  }

  get(column) {
    const width = this.#read()[column]
    return Number.isFinite(width) ? width : null
  }

  set(column, width) {
    if (!Number.isFinite(width)) return

    const widths = this.#read()
    widths[column] = width
    this.#write(widths)
  }

  #read() {
    try {
      const value = window.localStorage.getItem(this.key)
      if (value === null) return {}

      const widths = JSON.parse(value)
      if (!widths || typeof widths !== "object" || Array.isArray(widths)) {
        return {}
      }

      return widths
    } catch (_error) {
      return {}
    }
  }

  #write(widths) {
    try {
      window.localStorage.setItem(this.key, JSON.stringify(widths))
    } catch (_error) {}
  }
}

export default class extends Controller {
  static targets = ["handle"]

  static values = {
    minWidth: Number,
    // Local value
    mobileMode: { type: Boolean, default: false }
  }

  #columnWidthStore = null
  #drag = null

  connect() {
    this.#columnWidthStore = new ColumnWidthStore(COLUMN_WIDTH_STORE_KEY)
    this.mobileModeValue = this.#isMobile()

    this.#restoreWidth()
  }

  disconnect() {
    this.#drag = null
    this.#columnWidthStore = null
  }

  handleWindowResize(_event) {
    this.mobileModeValue = this.#isMobile()
  }

  mobileModeValueChanged() {
    if (!this.hasHandleTarget) return

    this.handleTarget.hidden = this.mobileModeValue
  }

  startResize(event) {
    if (!event.isPrimary || event.button !== 0 || this.mobileModeValue) return

    event.preventDefault()
    this.handleTarget.setPointerCapture(event.pointerId)
    this.#drag = {
      startX: event.clientX,
      startWidth: this.element.getBoundingClientRect().width,
      width: null
    }
  }

  // The resize starts on the first move, so that a click or a double click
  // on the handle does not fix the width of the subject column.
  resize(event) {
    if (!this.#drag) return

    const dx = event.clientX - this.#drag.startX
    if (this.#drag.width === null) {
      if (dx === 0) return

      this.dispatch("resize-start")
    }
    this.#drag.width = Math.max(this.minWidthValue, this.#drag.startWidth + dx)
    this.#setWidth(this.#drag.width)
  }

  endResize() {
    if (!this.#drag) return

    const { startWidth, width } = this.#drag
    this.#drag = null
    if (width !== null && width !== startWidth) this.#saveWidth(width)
  }

  get #columnName() {
    return this.element.dataset.ganttColumn
  }

  fitWidth() {
    const extraPadding = 10
    let width = 0

    // Temporarily apply this class to measure the content width needed to fit the column.
    this.element.classList.add("gantt-column-measuring")
    try {
      this.element.querySelectorAll(".gantt-pane > header, .gantt-row:not([hidden])").forEach((content) => {
        width = Math.max(width, content.getBoundingClientRect().width)
      })
    } finally {
      this.element.classList.remove("gantt-column-measuring")
    }

    width = Math.max(this.minWidthValue, Math.ceil(width) + extraPadding)
    this.dispatch("resize-start")
    this.#setWidth(width)
    this.#saveWidth(width)
  }

  #setWidth(width) {
    this.element.style.setProperty("--gantt-column-width", `${width}px`)
    this.dispatch("resize", { detail: { width } })
  }

  #restoreWidth() {
    const width = this.#columnWidthStore.get(this.#columnName)

    if (width !== null && width >= this.minWidthValue) {
      this.element.style.setProperty("--gantt-column-width", `${width}px`)
    }

    this.data.set("width-restored", "")
  }

  #saveWidth(width) {
    if (width < this.minWidthValue) return

    this.#columnWidthStore.set(this.#columnName, width)
  }

  #isMobile() {
    return !!(typeof window.isMobile === "function" && window.isMobile())
  }
}
