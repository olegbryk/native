// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

const applyTheme = (theme) => {
  document.documentElement.dataset.theme = theme
  document.cookie = `native_theme=${theme}; path=/; max-age=31536000; samesite=lax`
  const dark = theme === "dark"

  document.querySelectorAll("[data-theme-light-src][data-theme-dark-src]").forEach((image) => {
    const source = dark ? image.dataset.themeDarkSrc : image.dataset.themeLightSrc
    if (image.getAttribute("src") !== source) image.src = source
  })

  document.querySelectorAll("[data-theme-toggle]").forEach((button) => {
    const label = dark ? "Switch to light theme" : "Switch to dark theme"
    button.setAttribute("aria-label", label)
    button.setAttribute("title", label)
    button.textContent = dark ? "☀" : "◐"
  })
}

const systemColorScheme = window.matchMedia("(prefers-color-scheme: dark)")
const applySystemTheme = () => applyTheme(systemColorScheme.matches ? "dark" : "light")

document.addEventListener("turbo:load", () => {
  applyTheme(localStorage.getItem("native-theme") || (systemColorScheme.matches ? "dark" : "light"))
})

document.addEventListener("click", (event) => {
  if (!event.target.closest("[data-theme-toggle]")) return

  const theme = document.documentElement.dataset.theme === "dark" ? "light" : "dark"
  localStorage.setItem("native-theme", theme)
  applyTheme(theme)
})

systemColorScheme.addEventListener("change", () => {
  if (!localStorage.getItem("native-theme")) applySystemTheme()
})
