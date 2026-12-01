import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "examples"]
  static values = { url: String }

  async toggle() {
    const opening = this.examplesTarget.hidden
    this.examplesTarget.hidden = !opening
    this.buttonTarget.setAttribute("aria-expanded", opening)
    this.buttonTarget.querySelector("span").textContent = opening ? "▾" : "▸"
    if (!opening || this.examplesTarget.dataset.loaded) return

    this.examplesTarget.textContent = "Завантаження…"
    try {
      const response = await fetch(this.urlValue, { headers: { Accept: "application/json" } })
      if (!response.ok) throw new Error("Request failed")
      const { word, terms = [word], examples } = await response.json()
      this.examplesTarget.replaceChildren()
      if (examples.length === 0) {
        this.examplesTarget.textContent = "Реплік не знайдено."
      } else {
        const list = document.createElement("ol")
        examples.forEach(({ time, text }) => {
          const item = document.createElement("li")
          const timestamp = document.createElement("time")
          timestamp.textContent = time
          item.append(timestamp, document.createTextNode(" "))
          this.appendHighlightedText(item, text, terms)
          list.append(item)
        })
        this.examplesTarget.append(list)
      }
      this.examplesTarget.dataset.loaded = "true"
    } catch {
      this.examplesTarget.textContent = "Не вдалося завантажити репліки."
    }
  }

  appendHighlightedText(container, text, terms) {
    const escaped = terms
      .sort((left, right) => right.length - left.length)
      .map((term) => term.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"))
    const pattern = new RegExp(`(?<![\\p{L}])(?:${escaped.join("|")})(?![\\p{L}])`, "giu")
    let cursor = 0

    for (const match of text.matchAll(pattern)) {
      container.append(document.createTextNode(text.slice(cursor, match.index)))
      const highlight = document.createElement("strong")
      highlight.textContent = match[0]
      container.append(highlight)
      cursor = match.index + match[0].length
    }

    container.append(document.createTextNode(text.slice(cursor)))
  }
}
