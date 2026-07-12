export const STAFF_ROLES = ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER', 'PHARMACIEN', 'LABORANTIN', 'BIOLOGISTE', 'COMPTABLE']

export const GUEST_PUBLIC_PATHS = [
  '/accueil', '/a-propos', '/contact', '/login', '/login-staff', '/register', '/verify-mfa',
  '/forgot-password', '/reset-password', '/installation',
  '/medecins', '/rendez-vous', '/pharmacie-boutique',
]

/** Pages du portail patient consultables par le staff en mode aperçu (lecture seule). */
export const STAFF_PREVIEW_PATHS = [
  '/accueil', '/a-propos', '/contact', '/medecins', '/rendez-vous', '/pharmacie-boutique',
]

const STAFF_PREVIEW_KEY = 'staff_patient_preview'

export function isStaffPatientPreview() {
  return sessionStorage.getItem(STAFF_PREVIEW_KEY) === '1' && isStaff()
}

export function setStaffPatientPreview(on) {
  if (on) sessionStorage.setItem(STAFF_PREVIEW_KEY, '1')
  else sessionStorage.removeItem(STAFF_PREVIEW_KEY)
}

/** Vide toute session locale (JWT, MFA, aperçu staff). */
export function clearAuthSession() {
  const keys = [
    'isAuthenticated',
    'user',
    'access_token',
    'refresh_token',
    'mfa_email',
  ]
  keys.forEach((k) => localStorage.removeItem(k))
  sessionStorage.removeItem('mfa_email')
  setStaffPatientPreview(false)
}

export async function performLogout(router, apiLogoutFn) {
  try {
    if (apiLogoutFn) await apiLogoutFn()
  } catch (_) {
    /* serveur injoignable : on efface quand même la session locale */
  }
  clearAuthSession()
  if (router) {
    await router.push({ path: '/login', query: { logout: '1' } })
  }
}

export function isAuthenticated() {
  return localStorage.getItem('isAuthenticated') === 'true'
}

export function getCurrentUser() {
  try {
    return JSON.parse(localStorage.getItem('user') || '{}')
  } catch {
    return {}
  }
}

export function getUserRole() {
  const user = getCurrentUser()
  if (user.role) return user.role
  if (user.is_patient || user.patient_id) return 'PATIENT'
  return null
}

export function isPatient() {
  const role = getUserRole()
  if (role === 'PATIENT') return true
  if (role && STAFF_ROLES.includes(role)) return false
  return isAuthenticated()
}

export function isStaff() {
  const role = getUserRole()
  return role && STAFF_ROLES.includes(role)
}

/** Nom affiché dans l'interface — jamais l'email pour les patients */
export function getDisplayName() {
  const user = getCurrentUser()
  if (!user || !Object.keys(user).length) return 'Visiteur'

  if (user.display_name) return user.display_name
  if (user.prenom) return user.prenom
  if (user.identifiant) return user.identifiant

  const role = getUserRole()
  if (role === 'PATIENT' || user.patient_id) {
    if (user.patient_id) return `Patient #${String(user.patient_id).padStart(5, '0')}`
    return 'Patient'
  }

  if (user.first_name) return user.first_name
  if (user.username && !user.username.includes('@')) return user.username
  return 'Personnel'
}

export function getHomeRoute() {
  const role = getUserRole()
  if (role === 'SECRETAIRE') return '/secretariat'
  if (role === 'PHARMACIEN') return '/pharmacie-hub'
  if (role === 'MEDECIN') return '/medecin'
  if (role === 'LABORANTIN') return '/laboratoire/laborantin'
  if (role === 'BIOLOGISTE') return '/laboratoire/biologiste'
  if (role === 'COMPTABLE') return '/comptabilite-hub'
  if (role === 'INFIRMIER') return '/infirmerie-hub'
  if (isStaff()) return '/dashboard'
  if (isAuthenticated()) return '/mon-espace'
  return '/accueil'
}

export function canAccessRoute(meta) {
  if (!meta?.roles) return true
  const role = getUserRole()
  if (!role) return meta.roles.includes('PATIENT') || meta.guestBrowse
  if (role === 'SUPER_ADMIN') return true
  return meta.roles.includes(role)
}

export function persistUser(user) {
  if (!user) return
  const normalized = { ...user }
  if (!normalized.role && (normalized.is_patient || normalized.patient_id)) {
    normalized.role = 'PATIENT'
  }
  localStorage.setItem('user', JSON.stringify(normalized))
}

export function getRoleLabel(role) {
  const labels = {
    ADMIN: 'Administrateur',
    SUPER_ADMIN: 'Super administrateur',
    SECRETAIRE: 'Secrétariat',
    MEDECIN: 'Médecin',
    INFIRMIER: 'Infirmier(ère)',
    PHARMACIEN: 'Pharmacie',
    LABORANTIN: 'Laborantin',
    BIOLOGISTE: 'Biologiste',
    COMPTABLE: 'Comptabilité',
    PATIENT: 'Patient',
  }
  return labels[role] || role
}
