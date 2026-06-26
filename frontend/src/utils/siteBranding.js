/** URL absolue du logo (paramètres backend /media) */
export function resolveLogoUrl(logoUrl) {
  if (!logoUrl) return null
  if (logoUrl.startsWith('http://') || logoUrl.startsWith('https://')) return logoUrl
  if (logoUrl.startsWith('/')) return `${window.location.origin}${logoUrl}`
  return logoUrl
}

/** Applique la couleur primaire des paramètres au design system */
export function applySiteTheme(settings) {
  if (!settings?.couleur_primaire) return
  const root = document.documentElement
  root.style.setProperty('--sghi-teal', settings.couleur_primaire)
}

export function buildMapEmbedUrl(adresse) {
  const q = encodeURIComponent(adresse || 'CHU Brazzaville, République du Congo')
  return `https://maps.google.com/maps?q=${q}&hl=fr&z=15&output=embed`
}
