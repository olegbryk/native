import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["filter", "list", "emptyMessage", "announcement"]

  async submit(event) {
    const form = event.target.closest(".word-actions form")
    if (!form || !this.element.contains(form)) return

    event.preventDefault()
    const button = event.submitter || form.querySelector("button[type='submit']")
    if (button?.disabled) return

    const item = form.closest(".vocabulary-item, .lemma-item, .profile-word-item")
    const enabledButtons = [...(item?.querySelectorAll("button:not(:disabled)") || [])]
    enabledButtons.forEach((itemButton) => { itemButton.disabled = true })
    if (this.hasAnnouncementTarget) this.announcementTarget.textContent = ""

    try {
      const response = await fetch(form.action, {
        method: form.method.toUpperCase(),
        body: new FormData(form),
        headers: { Accept: "application/json" },
        credentials: "same-origin"
      })
      if (!response.ok) throw new Error("Could not save this status. Please try again.")

      const { counts, profile } = await response.json()
      this.filterTargets.forEach((filter) => {
        const count = filter.querySelector("[data-vocabulary-status-target='count']")
        if (count && Object.hasOwn(counts, filter.dataset.status)) {
          count.textContent = counts[filter.dataset.status]
        }
      })
      if (profile) this.updateProfile(profile)

      const nextItem = item?.nextElementSibling
      item?.remove()
      const list = this.hasListTarget ? this.listTarget : null
      const emptyMessage = this.hasEmptyMessageTarget ? this.emptyMessageTarget : null
      if (emptyMessage && list) {
        emptyMessage.hidden = list.querySelector(".vocabulary-item, .lemma-item, .profile-word-item") !== null
      }
      nextItem?.querySelector(".vocabulary-row-toggle, .lemma-toggle")?.click()
      if (this.hasAnnouncementTarget) this.announcementTarget.textContent = "Status saved."
    } catch (error) {
      enabledButtons.forEach((itemButton) => { itemButton.disabled = false })
      if (this.hasAnnouncementTarget) this.announcementTarget.textContent = error.message
    }
  }

  updateProfile(profile) {
    Object.entries({
      words: profile.total_words,
      known: profile.word_counts.known,
      unknown: profile.word_counts.unknown,
      learning: profile.word_counts.learning,
      lemmas: profile.total_lemmas,
      knownPercent: `${profile.known_percent}% known`
    }).forEach(([key, value]) => {
      const target = this.element.querySelector(`[data-profile-count='${key}']`)
      if (target) target.textContent = value
    })

    this.element.querySelectorAll("[data-profile-width]").forEach((segment) => {
      segment.style.width = `${profile.status_widths[segment.dataset.profileWidth]}%`
    })

    const track = this.element.querySelector("[data-profile-progress-track]")
    if (track) {
      track.setAttribute("aria-label", `${profile.known_percent}% known, ${Math.round(profile.status_widths.unknown)}% don't know, ${Math.round(profile.status_widths.learning)}% learning`)
    }

    const summary = this.element.querySelector("[data-profile-summary]")
    if (summary) {
      summary.textContent = `${profile.word_counts.known} known · ${profile.word_counts.unknown} don't know · ${profile.word_counts.learning} learning`
    }
  }
}
