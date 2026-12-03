import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["filter", "list", "emptyMessage", "announcement"]

  async submit(event) {
    const form = event.target.closest(".word-actions form")
    if (!form || !this.element.contains(form)) return

    event.preventDefault()
    const button = event.submitter || form.querySelector("button[type='submit']")
    if (button?.disabled) return

    const item = form.closest(".vocabulary-item, .lemma-item")
    const enabledButtons = [...(item?.querySelectorAll("button:not(:disabled)") || [])]
    enabledButtons.forEach((itemButton) => { itemButton.disabled = true })
    this.announcementTarget.textContent = ""

    try {
      const response = await fetch(form.action, {
        method: form.method.toUpperCase(),
        body: new FormData(form),
        headers: { Accept: "application/json" },
        credentials: "same-origin"
      })
      if (!response.ok) throw new Error("Could not save this status. Please try again.")

      const { counts } = await response.json()
      this.filterTargets.forEach((filter) => {
        const count = filter.querySelector("[data-vocabulary-status-target='count']")
        if (count && Object.hasOwn(counts, filter.dataset.status)) {
          count.textContent = counts[filter.dataset.status]
        }
      })

      const nextItem = item?.nextElementSibling
      item?.remove()
      this.emptyMessageTarget.hidden = this.listTarget.querySelector(".vocabulary-item, .lemma-item") !== null
      nextItem?.querySelector(".vocabulary-row-toggle, .lemma-toggle")?.click()
      this.announcementTarget.textContent = "Status saved."
    } catch (error) {
      enabledButtons.forEach((itemButton) => { itemButton.disabled = false })
      this.announcementTarget.textContent = error.message
    }
  }
}
