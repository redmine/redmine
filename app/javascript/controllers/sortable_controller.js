/**
 * Redmine - project management software
 * Copyright (C) 2006-  Jean-Philippe Lang
 * This code is released under the GNU General Public License.
 */

import { Controller } from "@hotwired/stimulus"
import { put } from "@rails/request.js"

// Lets the user reorder the child elements by dragging their handle. The
// dragged element itself moves through the list and is shifted to follow the
// pointer, leaving its slot empty as the drop indicator.
//
// Lists sharing the same group value can exchange elements. When the handle
// has data-reorder-url and data-reorder-param (see the reorder_handle helper),
// the new position is saved.
//
// Events dispatched on the list that receives the element:
// * sortable:update - when the order changed (event.detail.item and
//   event.detail.from, the list the element came from)
const DRAG_THRESHOLD = 3
const SCROLL_MARGIN = 40
const SCROLL_SPEED = 10

export default class extends Controller {
  static values = {
    handle: { type: String, default: ".sort-handle" },
    items: String,
    group: String,
    firstPosition: { type: Number, default: 1 }
  }

  connect() {
    this.onPointerDown = this.onPointerDown.bind(this)
    this.onPointerMove = this.onPointerMove.bind(this)
    this.onPointerUp = this.onPointerUp.bind(this)
    this.onKeydown = this.onKeydown.bind(this)
    this.cancel = this.cancel.bind(this)
    this.element.addEventListener("pointerdown", this.onPointerDown)
  }

  disconnect() {
    this.element.removeEventListener("pointerdown", this.onPointerDown)
    this.finish()
  }

  onPointerDown(event) {
    if (!event.isPrimary || event.button !== 0 || this.drag) return

    const handle = event.target.closest(this.handleValue)
    if (!handle || handle.closest('[data-controller~="sortable"]') !== this.element) return

    const item = this.itemOf(handle, this.element)
    if (!item) return

    event.preventDefault()
    this.drag = {
      item,
      handle,
      from: this.element,
      nextSibling: item.nextSibling,
      startX: event.clientX,
      startY: event.clientY,
      started: false
    }
    document.addEventListener("pointermove", this.onPointerMove)
    document.addEventListener("pointerup", this.onPointerUp)
    document.addEventListener("pointercancel", this.cancel)
    document.addEventListener("keydown", this.onKeydown)
  }

  onPointerMove(event) {
    const drag = this.drag
    drag.x = event.clientX
    drag.y = event.clientY
    if (!drag.started) {
      if (Math.hypot(drag.x - drag.startX, drag.y - drag.startY) < DRAG_THRESHOLD) return

      drag.started = true
      const rect = drag.handle.getBoundingClientRect()
      drag.offsetX = drag.startX - rect.left
      drag.offsetY = drag.startY - rect.top
      drag.item.classList.add("sortable-item-dragging")
      document.documentElement.classList.add("sortable-dragging")
    }
    this.reposition()
    this.autoScroll()
  }

  // Keeps the handle under the pointer, even when the element is resized by
  // moving to a list of a different width. Lists without a group are
  // vertical, so the element only follows the pointer up and down.
  followPointer() {
    const { item, handle, x, y, offsetX, offsetY } = this.drag
    item.style.transform = ""
    const rect = handle.getBoundingClientRect()
    const dx = this.groupValue ? x - offsetX - rect.left : 0
    const dy = y - offsetY - rect.top
    item.style.transform = `translate(${dx}px, ${dy}px)`
  }

  onPointerUp() {
    const { item, handle, from, nextSibling, started } = this.drag
    this.finish()
    if (!started) return

    const list = item.parentElement
    if (list === from && item.nextSibling === nextSibling) return

    this.dispatch("update", { target: list, detail: { item, from } })
    if (handle.dataset.reorderUrl) this.savePosition(item, handle, () => from.insertBefore(item, nextSibling))
  }

  onKeydown(event) {
    if (event.key === "Escape") this.cancel()
  }

  cancel() {
    const { item, from, nextSibling } = this.drag
    this.finish()
    from.insertBefore(item, nextSibling)
  }

  finish() {
    if (!this.drag) return

    cancelAnimationFrame(this.scrollFrame)
    this.scrollFrame = null
    this.drag.item.classList.remove("sortable-item-dragging")
    this.drag.item.style.transform = ""
    document.documentElement.classList.remove("sortable-dragging")
    document.removeEventListener("pointermove", this.onPointerMove)
    document.removeEventListener("pointerup", this.onPointerUp)
    document.removeEventListener("pointercancel", this.cancel)
    document.removeEventListener("keydown", this.onKeydown)
    this.drag = null
  }

  // Inserts the dragged element before the first other element whose middle
  // is below the pointer
  reposition() {
    const { item, x, y } = this.drag
    const list = this.listAt(x, y) || item.parentElement
    const items = this.itemsOf(list).filter((element) => element !== item)
    const next = items.find((element) => {
      const rect = element.getBoundingClientRect()
      return y < rect.top + rect.height / 2
    })
    if (next) {
      if (item.nextElementSibling !== next) list.insertBefore(item, next)
    } else if (items.length === 0) {
      if (item.parentElement !== list) list.appendChild(item)
    } else {
      const last = items[items.length - 1]
      if (last.nextElementSibling !== item) last.after(item)
    }
    this.followPointer()
  }

  listAt(x, y) {
    if (!this.groupValue) return this.element

    const list = document.elementFromPoint(x, y)?.closest('[data-controller~="sortable"]')
    return list?.dataset.sortableGroupValue === this.groupValue ? list : null
  }

  itemsOf(list) {
    const selector = list.dataset.sortableItemsValue
    return Array.from(list.children).filter((element) => !selector || element.matches(selector))
  }

  itemOf(handle, list) {
    let element = handle
    while (element && element.parentElement !== list) element = element.parentElement
    return element && this.itemsOf(list).includes(element) ? element : null
  }

  // Scrolls the page while the pointer is near the top or bottom of the window
  autoScroll() {
    if (this.scrollFrame) return

    const step = () => {
      const { y } = this.drag
      const dy = y < SCROLL_MARGIN ? -SCROLL_SPEED : (y > window.innerHeight - SCROLL_MARGIN ? SCROLL_SPEED : 0)
      if (dy === 0) {
        this.scrollFrame = null
        return
      }

      window.scrollBy(0, dy)
      this.reposition()
      this.scrollFrame = requestAnimationFrame(step)
    }
    step()
  }

  async savePosition(item, handle, revert) {
    const url = new URL(handle.dataset.reorderUrl, window.location.href)
    if (url.origin !== window.location.origin) {
      console.warn(`sortable: the position was not saved because the URL is on another origin: ${url}`)
      revert()
      return
    }

    const param = handle.dataset.reorderParam
    const position = Array.from(item.parentElement.children).indexOf(item) + this.firstPositionValue
    handle.classList.add("ajax-loading")
    let response = null
    try {
      response = await put(url.toString(), {
        body: { [param]: { position } },
        responseKind: "script"
      })
    } catch {
      // A network error, which has no status code (reported as 0 like jQuery did)
    } finally {
      handle.classList.remove("ajax-loading")
    }
    if (!response?.ok) {
      alert(response?.statusCode ?? 0)
      revert()
    }
  }
}
