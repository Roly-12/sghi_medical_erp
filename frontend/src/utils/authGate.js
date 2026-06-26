import { isAuthenticated } from './auth'

/**
 * Redirige vers la connexion si l'utilisateur tente une action protégée.
 * @returns {boolean} true si authentifié
 */
export function requireAuth(router, action = 'cette action') {
  if (isAuthenticated()) return true
  const redirect = router.currentRoute.value.fullPath
  router.push({ path: '/login', query: { redirect, reason: action } })
  return false
}

export function getLoginRedirect(route) {
  const r = route?.query?.redirect
  if (typeof r === 'string' && r.startsWith('/') && !r.startsWith('//')) return r
  return null
}
