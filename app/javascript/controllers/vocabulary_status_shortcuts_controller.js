import { Controller } from "@hotwired/stimulus"

const STATUS_BY_KEY = {
  ArrowLeft: "Known",
  ArrowRight: "Don't know",
  ArrowUp: "Learning"
}

export default class extends Controller {
  update(event) {
    const label = STATUS_BY_KEY[event.key]
    if (!label || event.target.closest("input, textarea, select, [contenteditable='true']")) return

    const focusedItem = event.target.closest(".vocabulary-item, .lemma-item")
    const item = focusedItem && this.element.contains(focusedItem)
      ? focusedItem
      : this.element.querySelector(".vocabulary-item, .lemma-item")
    if (!item) return

    const form = [...item.querySelectorAll(".word-actions form")].find((candidate) =>
      candidate.querySelector("button")?.textContent.trim() === label
    )
    const button = form?.querySelector("button")
    if (!button || button.disabled) return

    event.preventDefault()
    form.requestSubmit(button)
  }
}
