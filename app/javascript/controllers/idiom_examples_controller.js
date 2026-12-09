import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["examples"]
  static values = { url: String, phrase: String }

  connect() {
    if (this.element.open) this.load()
  }

  async load() {
    if (!this.element.open || this.examplesTarget.dataset.loaded || this.loading) return

    this.loading = true
    this.examplesTarget.textContent = "Loading examples…"

    try {
      const response = await fetch(this.urlValue, {
        headers: { Accept: "application/json" },
        credentials: "same-origin"
      })
      if (!response.ok) throw new Error("Request failed")

      const { examples } = await response.json()
      this.examplesTarget.replaceChildren()
      if (examples.length === 0) {
        this.examplesTarget.textContent = "No examples found."
      } else {
        examples.slice(0, 3).forEach((example) => this.appendExample(example))
      }
      this.examplesTarget.dataset.loaded = "true"
    } catch {
      this.examplesTarget.textContent = "Couldn't load examples. Open this idiom to try again."
    } finally {
      this.loading = false
    }
  }

  appendExample({ text, time }) {
    const quote = document.createElement("blockquote")
    const paragraph = document.createElement("p")
    const phrase = this.phraseValue.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
    const pattern = new RegExp(`(?<![\\p{L}\\p{N}])${phrase}(?![\\p{L}\\p{N}])`, "giu")
    let cursor = 0

    for (const match of text.matchAll(pattern)) {
      paragraph.append(document.createTextNode(text.slice(cursor, match.index)))
      const strong = document.createElement("strong")
      strong.textContent = match[0]
      paragraph.append(strong)
      cursor = match.index + match[0].length
    }
    paragraph.append(document.createTextNode(text.slice(cursor)))

    const timestamp = document.createElement("cite")
    timestamp.textContent = time
    quote.append(paragraph, timestamp)
    this.examplesTarget.append(quote)
  }
}
