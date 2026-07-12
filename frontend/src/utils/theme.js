const THEME_KEY = 'theme'

function applyColorScheme(dark) {
  document.documentElement.style.colorScheme = dark ? 'dark' : 'light'
}

export function loadTheme() {
  const saved = localStorage.getItem(THEME_KEY)
  const preferDark = saved === 'dark'
    || (saved !== 'light' && window.matchMedia('(prefers-color-scheme: dark)').matches)
  document.documentElement.classList.toggle('dark', preferDark)
  applyColorScheme(preferDark)
  return preferDark
}

export function isDarkTheme() {
  return document.documentElement.classList.contains('dark')
}

export function setTheme(dark) {
  document.documentElement.classList.toggle('dark', dark)
  localStorage.setItem(THEME_KEY, dark ? 'dark' : 'light')
  applyColorScheme(dark)
  window.dispatchEvent(new CustomEvent('sghi-theme-change', { detail: { dark } }))
}

export function toggleTheme() {
  setTheme(!isDarkTheme())
  return isDarkTheme()
}
