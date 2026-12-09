import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { url: String, title: String }

  play() {
    const iframe = document.createElement("iframe")
    iframe.src = this.urlValue
    iframe.title = this.titleValue
    iframe.allow = "accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
    iframe.referrerPolicy = "strict-origin-when-cross-origin"
    iframe.allowFullscreen = true

    this.element.replaceChildren(iframe)
  }
}
