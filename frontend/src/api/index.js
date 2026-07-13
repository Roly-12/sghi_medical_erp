const PROD_RENDER_API = 'https://sghi-medical-erp.onrender.com'

/** En prod Vercel, appeler Render directement (CORS configuré côté Django). */
export function getApiRoot() {
  if (typeof window !== 'undefined' && /\.vercel\.app$/i.test(window.location.hostname)) {
    return PROD_RENDER_API
  }
  return (import.meta.env.VITE_API_BASE_URL || '').replace(/\/$/, '')
}

export function getApiPrefix() {
  const root = getApiRoot()
  return root ? `${root}/api/v1` : '/api/v1'
}

/** Compat — préférer getApiPrefix() dans le code nouveau. */
export const API_PREFIX = '/api/v1'

function absoluteApiPrefix() {
  const prefix = getApiPrefix()
  return prefix.startsWith('http') ? prefix : `${window.location.origin}${prefix}`
}

/** URL SSE — same-origin sur Vercel (proxy), direct ailleurs. */
export function getEventStreamUrl(token) {
  return `${absoluteApiPrefix().replace(/\/$/, '')}/events/stream?token=${encodeURIComponent(token)}`
}

/** URL absolue pour /media/... renvoyé par l'API */
export function resolveMediaUrl(url) {
  if (!url) return null
  if (/^(https?:|data:)/i.test(url)) return url
  const base = getApiRoot().replace(/\/$/, '')
  const path = url.startsWith('/') ? url : `/${url}`
  return base ? `${base}${path}` : path
}

let csrfToken = null
let refreshInFlight = null
let apiWarmedUp = false
let warmupPromise = null

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms))
}

/** Réveille Render (plan gratuit) avant la rafale de requêtes au chargement. */
export async function warmupApi() {
  if (apiWarmedUp) return true
  if (warmupPromise) return warmupPromise
  warmupPromise = (async () => {
    const maxAttempts = 8
    for (let attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        const res = await fetch(`${getApiPrefix()}/health`, { credentials: 'include' })
        if (res.ok) {
          apiWarmedUp = true
          return true
        }
      } catch {
        /* Render en cold start */
      }
      await sleep(Math.min(2000 * (2 ** attempt), 15000))
    }
    return false
  })()
  return warmupPromise
}

function isAuthExemptPath(path) {
  return /\/(login|refresh-token|csrf|send-mfa|verify-mfa|auth\/)/.test(path)
}

/** Renouvelle le JWT access via refresh_token (partagé entre requêtes concurrentes). */
export async function refreshAccessToken() {
  const stored = localStorage.getItem('refresh_token')
  if (!stored) return null
  if (refreshInFlight) return refreshInFlight
  refreshInFlight = (async () => {
    try {
      const res = await fetch(`${getApiPrefix()}/refresh-token`, {
        method: 'POST',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refresh_token: stored }),
      })
      const text = await res.text()
      let data
      try {
        data = JSON.parse(text)
      } catch {
        data = null
      }
      if (!res.ok || !data?.success || !data.access_token) return null
      localStorage.setItem('access_token', data.access_token)
      if (data.refresh_token) localStorage.setItem('refresh_token', data.refresh_token)
      return data.access_token
    } catch {
      return null
    } finally {
      refreshInFlight = null
    }
  })()
  return refreshInFlight
}

async function forceReLogin() {
  const { clearAuthSession } = await import('../utils/auth')
  clearAuthSession()
  if (typeof window === 'undefined') return
  const path = window.location.pathname
  if (path.startsWith('/login') || path.startsWith('/verify-mfa')) return
  const staffHint = /\/(dashboard|medecin|secretariat|pharmacie|laboratoire|comptabilite|infirmerie|admin|audit|reports|settings)/.test(path)
  window.location.assign(staffHint ? '/login-staff?session=expired' : '/login?session=expired')
}

export const initCsrf = async () => {
  try {
    const data = await request('/csrf')
    csrfToken = data.csrfToken
  } catch {
    /* CSRF optionnel pour JWT Bearer */
  }
}

const getCsrfFromCookie = () => {
  const m = document.cookie.match(/csrftoken=([^;]+)/)
  return m ? decodeURIComponent(m[1]) : null
}

/** Message utilisateur lisible — masque les tracebacks techniques */
export function formatApiError(err, fallback = 'Une erreur est survenue. Réessayez.') {
  if (!err) return fallback
  if (typeof err === 'string') {
    if (err.includes('Traceback') || err.includes('django.') || err.length > 240) return fallback
    return err
  }
  const msg = err.error || err.detail || err.message
  if (Array.isArray(err.detail) && err.detail.length) {
    const first = err.detail[0]
    if (first?.msg) return `Données invalides : ${first.msg}`
  }
  if (typeof err.detail === 'string' && err.detail.trim()) {
    return err.detail
  }
  if (typeof msg === 'string' && msg.trim()) {
    if (msg.includes('Traceback') || msg.includes('IntegrityError') || msg.includes('django.db')
      || msg.includes('DoesNotExist') || msg.includes('matches the given query')) {
      return fallback
    }
    return msg
  }
  return fallback
}

function sanitizeHttpError(data, rawText, status) {
  const fallback = status >= 500
    ? 'Erreur serveur. Réessayez dans un instant.'
    : 'Requête refusée. Vérifiez les informations saisies.'
  if (typeof data === 'object' && data !== null) {
    const msg = data.error || data.detail || data.message
    if (typeof msg === 'string' && (msg.includes('Traceback') || msg.includes('IntegrityError') || msg.includes('django.'))) {
      return { error: fallback, _httpStatus: status }
    }
    return { ...data, _httpStatus: status }
  }
  if (typeof rawText === 'string' && (rawText.includes('Traceback') || rawText.includes('IntegrityError') || rawText.includes('django.'))) {
    return { error: fallback, _httpStatus: status }
  }
  const short = typeof rawText === 'string' && rawText.length < 200 ? rawText : fallback
  return { error: short || fallback, _httpStatus: status }
}

const TRANSIENT_HTTP = new Set([502, 503, 504])

let activeRequests = 0
const MAX_CONCURRENT = 3
const waitQueue = []

async function acquireSlot() {
  if (activeRequests < MAX_CONCURRENT) {
    activeRequests += 1
    return
  }
  await new Promise((resolve) => waitQueue.push(resolve))
  activeRequests += 1
}

function releaseSlot() {
  activeRequests -= 1
  const next = waitQueue.shift()
  if (next) next()
}

const request = async (path, options = {}, retries = { transient: 0, auth: false }) => {
  let url = path
  if (!path.startsWith('/api') && !path.startsWith('http')) {
    url = `${getApiPrefix()}${path.startsWith('/') ? path : '/' + path}`
  }

  const { headers: optionHeaders = {}, ...restOptions } = options
  const token = localStorage.getItem('access_token')
  const isFormData = restOptions.body instanceof FormData
  const headers = { ...optionHeaders }

  if (!isFormData) {
    headers['Content-Type'] = headers['Content-Type'] || 'application/json'
  }
  if (token) {
    headers['Authorization'] = `Bearer ${token}`
  }
  const csrf = csrfToken || getCsrfFromCookie()
  if (csrf && restOptions.method && restOptions.method !== 'GET') {
    headers['X-CSRFToken'] = csrf
  }

  let response
  await acquireSlot()
  try {
    try {
      response = await fetch(url, {
        credentials: 'include',
        ...restOptions,
        headers,
      })
    } catch {
      if (retries.transient < 5) {
        retries.transient += 1
        await sleep(Math.min(2000 * (2 ** (retries.transient - 1)), 16000))
        return request(path, options, retries)
      }
      throw sanitizeHttpError(null, 'Erreur réseau', 503)
    }
  } finally {
    releaseSlot()
  }

  const text = await response.text()
  let data
  try {
    data = JSON.parse(text)
  } catch {
    data = text
  }

  if (!response.ok) {
    if (TRANSIENT_HTTP.has(response.status) && retries.transient < 5) {
      retries.transient += 1
      await sleep(Math.min(2000 * (2 ** (retries.transient - 1)), 16000))
      return request(path, options, retries)
    }
    if (
      response.status === 401
      && !retries.auth
      && token
      && !isAuthExemptPath(path)
    ) {
      retries.auth = true
      const newToken = await refreshAccessToken()
      if (newToken) {
        return request(path, options, retries)
      }
      await forceReLogin()
    }
    throw sanitizeHttpError(
      typeof data === 'object' ? data : null,
      text,
      response.status,
    )
  }
  if (data && typeof data === 'object' && data.success === false) {
    throw data
  }
  return data
}

/** POST sans exception — retourne toujours { success, ... } */
export async function postSafe(path, body = {}) {
  try {
    const data = await request(path, {
      method: 'POST',
      body: JSON.stringify(body),
    })
    return { success: true, ...data }
  } catch (err) {
    return {
      success: false,
      error: formatApiError(err, 'Erreur réseau'),
      _httpStatus: err?._httpStatus,
    }
  }
}

// ========== AUTHENTIFICATION ==========
export const login = async (username, password, staff = false) => {
  const res = await request('/login', {
    method: 'POST',
    body: JSON.stringify({ username, password, staff }),
  })
  await initCsrf()
  return res
}

export const forgotPassword = (username) => request('/auth/forgot-password', {
  method: 'POST',
  body: JSON.stringify({ username }),
})

export const resetPassword = (token, newPassword) => request('/auth/reset-password', {
  method: 'POST',
  body: JSON.stringify({ token, new_password: newPassword }),
})

export const ackCredentialsPopup = () => request('/auth/ack-credentials-popup', { method: 'POST' })

export const getSetupStatus = () => request('/setup/status')
export const bootstrapSetup = (data) => request('/setup/bootstrap', {
  method: 'POST',
  body: JSON.stringify(data),
})

export const getAdminUsers = () => request('/admin/users')
export const createAdminUser = (data) => request('/admin/users', { method: 'POST', body: JSON.stringify(data) })
export const updateAdminUser = (id, data) => request(`/admin/users/${id}`, { method: 'PATCH', body: JSON.stringify(data) })
export const deleteAdminUser = (id) => request(`/admin/users/${id}`, { method: 'DELETE' })
export const getPasswordRequests = (status = 'pending') => request(`/admin/password-requests?status=${status}`)
export const resolvePasswordRequest = (id, data) => request(`/admin/password-requests/${id}/resolve`, {
  method: 'POST',
  body: JSON.stringify(data),
})

export const registerPatient = (data) => request('/register/patient', {
  method: 'POST',
  body: JSON.stringify(data),
})

export const logout = () => request('/logout', { method: 'POST' })
export const getMe = () => request('/me')
export const getCsrfToken = () => request('/csrf')

// ========== PATIENTS ==========
export const unwrapList = (data) => (Array.isArray(data) ? data : data?.items || [])

export const getPatients = async (page = 1, pageSize = 200) => {
  const data = await request(`/patients?page=${page}&page_size=${pageSize}`)
  return unwrapList(data)
}

export const getPatientsPaginated = async (page = 1, pageSize = 50) => {
  const data = await request(`/patients?page=${page}&page_size=${pageSize}`)
  return {
    items: unwrapList(data),
    total: data.total ?? unwrapList(data).length,
    page: data.page ?? page,
    page_size: data.page_size ?? pageSize,
  }
}
export const getPatient = (id) => request(`/patients/${id}`)
export const createPatient = (data) => request('/patients', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const updatePatient = (id, data, version = null) => {
  const qs = version != null ? `?version=${version}` : ''
  return request(`/patients/${id}${qs}`, {
    method: 'PUT',
    body: JSON.stringify(data),
  })
}
export const deletePatient = (id) => request(`/patients/${id}`, {
  method: 'DELETE',
})

// ========== LITS ==========
export const getBeds = () => request('/lits')
export const getAvailableBeds = () => request('/lits/disponibles')
export const occupyBed = (id) => request(`/lits/${id}/occuper`, { method: 'PUT' })
export const freeBed = (id) => request(`/lits/${id}/liberer`, { method: 'PUT' })

// ========== HOSPITALISATIONS ==========
export const getHospitalisations = (page = 1, pageSize = 25) =>
  request(`/hospitalisations?page=${page}&page_size=${pageSize}`)
export const getActiveHospitalisations = () => request('/hospitalisations/actives')
export const createHospitalisation = (data) => request('/hospitalisations', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const dischargePatient = (id) => request(`/hospitalisations/${id}/sortie`, {
  method: 'POST',
})
export const transferHospitalisation = (id, data) => request(`/consultations/hospitalisations/${id}/transfert`, {
  method: 'POST',
  body: JSON.stringify(data),
})

// ========== PHARMACIE ==========
export const getPharmacyProducts = (page = 1, pageSize = 25) =>
  request(`/pharmacy/produits?page=${page}&page_size=${pageSize}`)
export const getPharmacyProductsStats = () => request('/pharmacy/produits/stats')
export const getCriticalProducts = () => request('/pharmacy/produits/critiques')
export const getPharmacyMovements = () => request('/pharmacy/mouvements')
export const getPharmacySuppliers = () => request('/pharmacy/fournisseurs')
export const createPharmacyMovement = (payload) => request('/pharmacy/mouvement', {
  method: 'POST',
  body: JSON.stringify(payload),
})
export const createProduct = (data) => request('/pharmacy/produits', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const updateProduct = (id, data) => request(`/pharmacy/produits/${id}`, {
  method: 'PUT',
  body: JSON.stringify(data),
})
export const deleteProduct = (id) => request(`/pharmacy/produits/${id}`, {
  method: 'DELETE',
})
export const createSupplier = (data) => request('/pharmacy/fournisseurs', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const deleteSupplier = (id) => request(`/pharmacy/fournisseurs/${id}`, { method: 'DELETE' })

// ========== LABORATOIRE ==========
export const getExamTypes = () => request('/laboratory/types')
export const createExamType = (data) => request('/laboratory/types', { method: 'POST', body: JSON.stringify(data) })
export const getExamens = (page = 1, pageSize = 25) =>
  request(`/laboratory/examens?page=${page}&page_size=${pageSize}`)
export const getExamensStats = () => request('/laboratory/examens/stats')
export const getExamensEnAttente = () => request('/laboratory/examens/en-attente')
export const getExamensAValider = () => request('/laboratory/examens/a-valider')
export const createExamen = (data) => request('/laboratory/examens', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const addPrelevement = (id) => request(`/laboratory/examens/${id}/prelevement`, { method: 'POST' })
export const addResultat = (id, data) => request(`/laboratory/examens/${id}/resultats`, {
  method: 'POST',
  body: JSON.stringify(data),
})
export const getResultat = (id) => request(`/laboratory/examens/${id}/resultats`)
export const affecterExamen = (id) => request(`/laboratory/examens/${id}/affectation`, { method: 'POST' })
export const validerExamenBiologiste = (id) => request(`/laboratory/examens/${id}/valider-biologiste`, { method: 'POST' })
export const publierExamen = (id) => request(`/laboratory/examens/${id}/publier`, { method: 'POST' })
export const getExamenPdfUrl = (id) => `${absoluteApiPrefix()}/laboratory/examens/${id}/pdf`

// ========== FACTURATION ==========
export const getFactures = (page = 1, pageSize = 25, { statut, patientId } = {}) => {
  const params = new URLSearchParams({ page, page_size: pageSize })
  if (statut) params.set('statut', statut)
  if (patientId) params.set('patient_id', patientId)
  return request(`/billing/factures?${params}`)
}
export const getFacturesStats = () => request('/billing/factures/stats')
export const createFacture = (data) => request('/billing/factures', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const getFacture = (id) => request(`/billing/factures/${id}`)
export const addLigneFacture = (data) => request('/billing/factures/lignes', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const getPaiements = (factureId) => request(`/billing/factures/${factureId}/paiements`)
export const getPaiementsRecents = (limit = 10) => request(`/billing/paiements/recents?limit=${limit}`)
export const addPaiement = (factureId, data) => request('/billing/paiements', {
  method: 'POST',
  body: JSON.stringify({ facture_id: factureId, ...data }),
})
export const exportPaiements = (factureId = null, modePaiement = null) => {
  let url = '/billing/paiements/export'
  const params = []
  if (factureId) params.push(`facture_id=${factureId}`)
  if (modePaiement) params.push(`mode_paiement=${modePaiement}`)
  if (params.length) url += '?' + params.join('&')
  window.location.href = `${absoluteApiPrefix()}${url}`
}
export const sendMFA = (email) => postSafe('/send-mfa', { email: (email || '').trim().toLowerCase() })
export const verifyMFA = async (email, code) => {
  const res = await postSafe('/verify-mfa', {
    email: (email || '').trim().toLowerCase(),
    code: String(code || '').trim(),
  })
  if (res.success) await initCsrf()
  return res
}
export const getAssurances = () => request('/billing/assurances')
export const getJournalComptable = (limit = 100) => request(`/billing/journal?limit=${limit}`)
export const facturerHospitalisation = (hospitalisationId) => request(`/billing/factures/auto-hospitalisation/${hospitalisationId}`, { method: 'POST' })

// ========== PARAMÈTRES ==========
export const getSettings = () => request('/parametres')
export const updateSettings = (payload) => request('/parametres', {
  method: 'PUT',
  body: JSON.stringify(payload),
})
export const uploadLogo = (file) => {
  const fd = new FormData()
  fd.append('logo', file)
  return request('/parametres/logo', { method: 'POST', body: fd })
}

// ========== DASHBOARD & RAPPORTS ==========
export const getDashboardStats = () => request('/dashboard/stats')
export const getReports = () => request('/reports/summary')
export const getNotifications = () => request('/notifications')

// ========== INFRASTRUCTURE ==========
export const getBatiments = () => request('/batiments')
export const createBatiment = (data) => request('/batiments', { method: 'POST', body: JSON.stringify(data) })
export const getServices = () => request('/services')
export const createService = (data) => request('/services', { method: 'POST', body: JSON.stringify(data) })
export const getChambres = () => request('/chambres')
export const createChambre = (data) => request('/chambres', { method: 'POST', body: JSON.stringify(data) })
export const createLit = (data) => request('/lits', { method: 'POST', body: JSON.stringify(data) })

// ========== PRESCRIPTIONS ==========
export const getPrescriptions = (page = 1, pageSize = 25) =>
  request(`/clinical/prescriptions?page=${page}&page_size=${pageSize}`)
export const createPrescription = (data) => request('/clinical/prescriptions', { method: 'POST', body: JSON.stringify(data) })
export const validerPrescription = (id) => request(`/clinical/prescriptions/${id}/valider`, { method: 'POST' })
export const signerPrescription = (id, payload = {}) => request(`/clinical/prescriptions/${id}/signer`, {
  method: 'POST',
  body: JSON.stringify(payload),
})

// ========== RH ==========
export const getPersonnel = (page = 1, pageSize = 25) => request(`/rh/personnel?page=${page}&page_size=${pageSize}`)
export const getPlanning = (page = 1, pageSize = 25, serviceId = null) => {
  const params = new URLSearchParams({ page, page_size: pageSize })
  if (serviceId) params.set('service_id', serviceId)
  return request(`/rh/planning?${params}`)
}

// ========== AUDIT ==========
export const getAuditLogs = () => request('/audit-logs')

export const createAssurance = (data) => request('/billing/assurances', { method: 'POST', body: JSON.stringify(data) })
export const createPatientAssurance = (data) => request('/billing/patient-assurances', { method: 'POST', body: JSON.stringify(data) })

export const getFacturePdfUrl = (id, numero = null) => {
  const qs = numero ? `?numero=${encodeURIComponent(numero)}` : ''
  return `${absoluteApiPrefix()}/billing/factures/${id}/pdf${qs}`
}

/** Ouvre le PDF facture (auth JWT + session). */
export async function openFacturePdf(id, numero = null) {
  const token = localStorage.getItem('access_token')
  const headers = {}
  if (token) headers['Authorization'] = `Bearer ${token}`
  const m = document.cookie.match(/csrftoken=([^;]+)/)
  if (m) headers['X-CSRFToken'] = decodeURIComponent(m[1])
  const res = await fetch(getFacturePdfUrl(id, numero), { credentials: 'include', headers })
  if (!res.ok) {
    let err = { error: 'Impossible de générer le PDF' }
    try { err = await res.json() } catch { /* binaire ou HTML */ }
    throw err
  }
  const blob = await res.blob()
  if (!blob.type.includes('pdf') && blob.size < 500) {
    throw { error: 'Réponse invalide du serveur (PDF attendu)' }
  }
  const url = URL.createObjectURL(blob)
  window.open(url, '_blank')
  setTimeout(() => URL.revokeObjectURL(url), 120000)
}

// ========== API PUBLIQUE (patients) ==========
export const getPublicDoctors = (specialite) => {
  const qs = specialite ? `?specialite=${encodeURIComponent(specialite)}` : ''
  return request(`/public/medecins${qs}`)
}
export const getSpecialites = () => request('/public/specialites')
export const getPublicStats = () => request('/public/stats')
export const getPublicPharmacyProducts = () => request('/public/pharmacie/produits')
export const createRendezVous = (data) => request('/public/rendez-vous', { method: 'POST', body: JSON.stringify(data) })
export const getMesRendezVous = () => request('/public/rendez-vous/mes')
export const createPharmacyOrder = (data) => request('/public/pharmacie/commandes', { method: 'POST', body: JSON.stringify(data) })
export const getMesCommandes = () => request('/public/pharmacie/commandes/mes')
export const getMesExamensLabo = () => request('/public/examens/mes')
export const getMedecinCreneaux = (medecinId, date) => request(`/public/medecins/${medecinId}/creneaux?date=${date}`)
export const sendContactMessage = (data) => request('/public/contact', { method: 'POST', body: JSON.stringify(data) })

// ========== CONSULTATIONS / CIM-10 ==========
export const searchCIM10 = (q = '') => request(`/consultations/cim10?q=${encodeURIComponent(q)}`)
export const getConsultations = (patientId, page = 1, pageSize = 25) => {
  const params = new URLSearchParams({ page, page_size: pageSize })
  if (patientId) params.set('patient_id', patientId)
  return request(`/consultations?${params}`)
}
export const createConsultation = (data) => request('/consultations', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const cloturerConsultation = (id) => request(`/consultations/${id}/cloturer`, { method: 'POST' })
export const uploadDocumentMedical = (patientId, titre, file, typeDocument = 'AUTRE') => {
  const fd = new FormData()
  fd.append('file', file)
  return request(`/consultations/documents?patient_id=${patientId}&titre=${encodeURIComponent(titre)}&type_document=${typeDocument}`, {
    method: 'POST',
    body: fd,
  })
}
export const getDocumentsPatient = (patientId) => request(`/consultations/documents/patient/${patientId}`)

// ========== INFIRMERIE ==========
export const saisirConstantes = (data) => request('/infirmerie/constantes', { method: 'POST', body: JSON.stringify(data) })
export const getConstantesPatient = (patientId) => request(`/infirmerie/constantes/patient/${patientId}`)
export const getTendancesConstantes = (patientId) => request(`/infirmerie/constantes/patient/${patientId}/tendances`)
export const creerPlanSoin = (data) => request('/infirmerie/plans-soin', { method: 'POST', body: JSON.stringify(data) })
export const administrerSoin = (planId) => request(`/infirmerie/plans-soin/${planId}/administrer`, { method: 'POST' })
export const getAlertesDosesOmises = () => request('/infirmerie/alertes/doses-omises')
export const getPlansSoinPatient = (patientId) => request(`/infirmerie/plans-soin/patient/${patientId}`)

// ========== MOBILE / MESSAGERIE ==========
export const getMesPlansSoin = () => request('/mobile/mes/plans-soin')
export const getMesConstantesTendances = () => request('/mobile/mes/constantes/tendances')
export const getMesRappelsMedicaments = () => request('/mobile/mes/rappels-medicaments')
export const creerRappelMedicament = (libelle, heureRappel) => request(
  `/mobile/rappels-medicaments?libelle=${encodeURIComponent(libelle)}&heure_rappel=${heureRappel}`,
  { method: 'POST' },
)
export const getMesSuiviPostOp = () => request('/mobile/mes/suivi-post-op')
export const creerSuiviPostOp = (data) => request('/mobile/mes/suivi-post-op', {
  method: 'POST',
  body: JSON.stringify(data),
})
export const getHospitalisationRecentePostOp = () => request('/mobile/mes/hospitalisation-recente')
export const registerPushToken = (token, platform = 'web') => request('/mobile/push/register', {
  method: 'POST',
  body: JSON.stringify({ token, platform }),
})
export const getPendingPush = () => request('/mobile/push/pending')
export const getConversations = () => request('/mobile/conversations')
export const creerConversation = (medecinId, sujet = 'Question médicale') => request(`/mobile/conversations?medecin_id=${medecinId}&sujet=${encodeURIComponent(sujet)}`, { method: 'POST' })
export const envoyerMessage = (conversationId, contenu) => request('/mobile/conversations/message', {
  method: 'POST',
  body: JSON.stringify({ conversation_id: conversationId, contenu }),
})
export const getMessages = async (conversationId, page = 1, pageSize = 50) => {
  const data = await request(`/mobile/conversations/${conversationId}/messages?page=${page}&page_size=${pageSize}`)
  return data?.items ?? (Array.isArray(data) ? data : [])
}
export const syncPushRegister = (token, platform = 'web') => request('/sync/push', {
  method: 'POST',
  body: JSON.stringify({ action: 'register_token', token, platform }),
})

// ========== AGENDA STAFF (RDV) ==========
export const getAgendaRendezVous = (statut) => {
  const qs = statut ? `?statut=${encodeURIComponent(statut)}` : ''
  return request(`/agenda/rendez-vous${qs}`)
}
export const confirmerRdv = (id) => postSafe(`/agenda/rendez-vous/${id}/confirmer`, {})
export const annulerRdv = (id) => postSafe(`/agenda/rendez-vous/${id}/annuler`, {})
export const mettreEnAttenteRdv = (id) => postSafe(`/agenda/rendez-vous/${id}/attente`, {})
export const terminerRdv = (id) => postSafe(`/agenda/rendez-vous/${id}/terminer`, {})
export const decalerRdv = (id, dateHeure) => postSafe(`/agenda/rendez-vous/${id}/decaler`, { date_heure: dateHeure })

// ========== COMMANDES PHARMACIE PATIENTS ==========
export const getCommandesPharmacie = (statut) => {
  const qs = statut ? `?statut=${encodeURIComponent(statut)}` : ''
  return request(`/pharmacy/commandes-patients${qs}`)
}
export const getCommandesPharmacieAFacturer = () => request('/pharmacy/commandes-patients/a-facturer')
export const confirmerCommandePharmacie = (id) => postSafe(`/pharmacy/commandes-patients/${id}/confirmer`, {})
export const annulerCommandePharmacie = (id, motif) => postSafe(`/pharmacy/commandes-patients/${id}/annuler`, { motif })
export const facturerCommandePharmacie = (id) => postSafe(`/pharmacy/commandes-patients/${id}/facturer`, {})

// ========== LABORANTIN DASHBOARD ==========
export const getLaborantinKPIs = () => request('/laborantin/dashboard/kpis')
export const getUrgentValidations = () => request('/laborantin/dashboard/urgent-validations')
export const getRecentLaboratoryOrders = (limit = 20) => request(`/laborantin/dashboard/recent-orders?limit=${limit}`)
export const getLaborantinSamples = (status, priority) => {
  const qs = new URLSearchParams()
  if (status) qs.append('status', status)
  if (priority) qs.append('priority', priority)
  const query = qs.toString()
  return request(`/laborantin/samples${query ? '?' + query : ''}`)
}
export const getTechnicianWorkload = () => request('/laborantin/technician-workload')
export const assignSample = (sampleId, technicianId) => postSafe(`/laborantin/samples/${sampleId}/assign`, { technician_id: technicianId })
export const validateSampleResult = (sampleId, payload) => postSafe(`/laborantin/samples/${sampleId}/validate`, payload)

export { request }

// ========== IA ASSISTANT ==========
export const getSuggestionIA = (diagnostic) => request(`/medecin/suggestion-ia?diagnostic=${encodeURIComponent(diagnostic)}`)
export const getRendezVousPrioritaires = () => request('/medecin/rendez-vous-prioritaires')

// ========== STATISTIQUES ==========
export const getMesStatistiques = () => request('/statistiques/mes-statistiques')
export const getStatistiquesRole = (role) => request(`/statistiques/role/${role}`)
export const getStatistiquesUser = (userId) => request(`/statistiques/${userId}`)
export const resetStatistiquesMensuelles = (userId) => request(`/statistiques/${userId}/reset-mensuel`, { method: 'POST' })

// ========== PROFIL ==========
export const updateProfile = (data) => request('/profile', { method: 'PUT', body: JSON.stringify(data) })

export const uploadPhoto = (formData) =>
  request('/profile/photo', { method: 'POST', body: formData })

// Compte mobile money du patient (utilisé pour les paiements simulés en ligne)
export const getMobileMoneyAccount = () => request('/patient/mobile-money-account')
export const saveMobileMoneyAccount = (data) => request('/patient/mobile-money-account', {
  method: 'POST',
  body: JSON.stringify(data),
})

// ========== MÉDECINS ==========
export const getDoctors = () => request('/medecins')
export const createDoctor = (data) => request('/medecins', {
  method: 'POST',
  body: JSON.stringify(data),
})

export const updateDoctor = (id, data) => request(`/medecins/${id}`, {
  method: 'PUT',
  body: JSON.stringify(data),
})

export const deleteDoctor = (id) => request(`/medecins/${id}`, {
  method: 'DELETE',
})

export const createDoctorAccount = (data) => request('/medecins/compte', {
  method: 'POST',
  body: JSON.stringify(data),
})