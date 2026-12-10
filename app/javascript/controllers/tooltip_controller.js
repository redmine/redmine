/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

import { Controller } from "@hotwired/stimulus"

// Shows the title of the hovered or focused element as a tooltip above it,
// instead of the native one. Elements with the no-tooltip class keep the
// native tooltip. The title attribute is removed while the tooltip is shown.
const SHOW_DELAY = 400
const GAP = 5
const TOOLTIP_ID = "hover-tooltip"

export default class extends Controller {
  connect() {
    this.tooltip = document.createElement("div")
    this.tooltip.id = TOOLTIP_ID
    this.tooltip.className = "hover-tooltip"
    this.tooltip.setAttribute("role", "tooltip")
    this.tooltip.hidden = true
    this.element.appendChild(this.tooltip)
    this.observer = new MutationObserver(() => {
      if (!this.current?.element.isConnected) this.hide()
    })
  }

  disconnect() {
    this.hide()
    this.tooltip.remove()
  }

  show(event) {
    if (this.current?.element.contains(event.target)) return

    const element = event.target.closest("[title]")
    if (!element || element.classList.contains("no-tooltip") || !element.title.trim()) return

    this.hide()
    this.current = { element, title: element.title, describedBy: element.getAttribute("aria-describedby") }
    element.removeAttribute("title")
    this.observer.observe(this.element, { childList: true, subtree: true })
    this.timer = setTimeout(() => this.open(), SHOW_DELAY)
  }

  leave(event) {
    if (!this.current) return

    const { element } = this.current
    if (!element.contains(event.target) || element.contains(event.relatedTarget)) return

    this.hide()
  }

  hide() {
    clearTimeout(this.timer)
    this.observer.disconnect()
    if (!this.current) return

    const { element, title, describedBy } = this.current
    this.current = null
    this.tooltip.hidden = true
    if (!element.hasAttribute("title")) element.setAttribute("title", title)
    if (describedBy) {
      element.setAttribute("aria-describedby", describedBy)
    } else {
      element.removeAttribute("aria-describedby")
    }
  }

  open() {
    const { element, title, describedBy } = this.current
    this.tooltip.textContent = title
    this.tooltip.hidden = false
    element.setAttribute("aria-describedby", [describedBy, TOOLTIP_ID].filter(Boolean).join(" "))
    this.position(element)
  }

  // Centers the tooltip above the element, or below it when there is no room
  // above, keeping it within the width of the window
  position(element) {
    // Measures the tooltip at the left edge, where its width is not limited
    // by the previous position
    this.tooltip.style.left = "0px"
    this.tooltip.style.top = "0px"
    const target = element.getBoundingClientRect()
    const { width, height } = this.tooltip.getBoundingClientRect()
    const maxLeft = document.documentElement.clientWidth - width
    const left = Math.max(0, Math.min(target.left + (target.width - width) / 2, maxLeft))
    const top = target.top - height - GAP >= 0 ? target.top - height - GAP : target.bottom + GAP
    this.tooltip.style.left = `${left + window.scrollX}px`
    this.tooltip.style.top = `${top + window.scrollY}px`
  }
}
