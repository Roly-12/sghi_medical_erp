const THEME_KEY = 'theme'

export function loadTheme() {
  const saved = localStorage.getItem(THEME_KEY)
  const preferDark = saved === 'dark'
    || (saved !== 'light' && window.matchMedia('(prefers-color-scheme: dark)').matches)
  document.documentElement.classList.toggle('dark', preferDark)
  return preferDark
}

export function isDarkTheme() {
  return document.documentElement.classList.contains('dark')
}

export function setTheme(dark) {
  document.documentElement.classList.toggle('dark', dark)
  localStorage.setItem(THEME_KEY, dark ? 'dark' : 'light')
  window.dispatchEvent(new CustomEvent('sghi-theme-change', { detail: { dark } }))
}

export function toggleTheme() {
  setTheme(!isDarkTheme())
  return isDarkTheme()
}
