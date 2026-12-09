import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["filter", "list", "emptyMessage", "announcement", "summary", "sentinel", "loading", "retry"]
  static values = {
    entriesUrl: String,
    list: String,
    status: String,
    afterId: Number,
    hasMore: Boolean,
    totalCount: Number
  }

  connect() {
    this.loadingMore = false
    this.loadMoreFailed = false
    if (this.hasEntriesUrlValue && this.hasMoreValue) this.observeSentinel()
  }

  disconnect() {
    this.intersectionObserver?.disconnect()
  }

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
      if (this.hasEntriesUrlValue && this.statusValue in counts) {
        this.totalCountValue = counts[this.statusValue]
      }

      const nextItem = item?.nextElementSibling
      item?.remove()
      const list = this.hasListTarget ? this.listTarget : null
      const emptyMessage = this.hasEmptyMessageTarget ? this.emptyMessageTarget : null
      if (emptyMessage && list) {
        emptyMessage.hidden = list.querySelector(".vocabulary-item, .lemma-item, .profile-word-item") !== null || this.hasMoreValue
      }
      this.updateListSummary()
      const nextItemToggle = nextItem?.querySelector(".vocabulary-row-toggle, .lemma-toggle, .idiom-disclosure-summary")
      if (nextItemToggle?.matches(".idiom-disclosure-summary")) {
        nextItemToggle.closest("details").open = true
      } else {
        nextItemToggle?.click()
      }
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

  async loadMore(event) {
    event?.preventDefault()
    if (!this.hasEntriesUrlValue || !this.hasMoreValue || this.loadingMore) return
    if (this.loadMoreFailed && event?.target !== this.retryTarget) return

    this.loadingMore = true
    this.loadingTarget.hidden = false
    this.retryTarget.hidden = true

    try {
      const url = new URL(this.entriesUrlValue, window.location.origin)
      url.searchParams.set("list", this.listValue)
      url.searchParams.set("status", this.statusValue)
      url.searchParams.set("after_id", this.afterIdValue)

      const response = await fetch(url, {
        headers: { Accept: "application/json" },
        credentials: "same-origin"
      })
      if (!response.ok) throw new Error("Could not load more words. Please try again.")

      const { html, after_id: afterId, has_more: hasMore, total_count: totalCount } = await response.json()
      this.listTarget.insertAdjacentHTML("beforeend", html)
      this.afterIdValue = afterId || this.afterIdValue
      this.hasMoreValue = hasMore
      this.totalCountValue = totalCount
      this.loadMoreFailed = false
      this.updateListSummary()
      this.emptyMessageTarget.hidden = this.listTarget.children.length > 0 || this.hasMoreValue
      this.sentinelTarget.hidden = !this.hasMoreValue
      if (!this.hasMoreValue) this.intersectionObserver?.disconnect()
      if (this.hasMoreValue) {
        this.retryTarget.hidden = Boolean(this.intersectionObserver)
        this.retryTarget.textContent = "Load more"
        this.intersectionObserver?.observe(this.sentinelTarget)
      }
    } catch {
      this.loadMoreFailed = true
      this.retryTarget.textContent = "Could not load more. Try again."
      this.retryTarget.hidden = false
      this.intersectionObserver?.unobserve(this.sentinelTarget)
    } finally {
      this.loadingMore = false
      this.loadingTarget.hidden = true
    }

    if (this.hasMoreValue && this.isSentinelNearViewport()) {
      requestAnimationFrame(() => this.loadMore())
    }
  }

  observeSentinel() {
    if (!("IntersectionObserver" in window)) {
      this.retryTarget.textContent = "Load more"
      this.retryTarget.hidden = false
      return
    }

    this.intersectionObserver = new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting) this.loadMore()
    }, { rootMargin: "300px 0px" })
    this.intersectionObserver.observe(this.sentinelTarget)
  }

  isSentinelNearViewport() {
    return this.sentinelTarget.getBoundingClientRect().top < window.innerHeight + 300
  }

  updateListSummary() {
    if (this.hasSummaryTarget && this.hasListTarget) {
      this.summaryTarget.textContent = `Showing ${this.listTarget.children.length} of ${this.totalCountValue}`
    }
  }
}
