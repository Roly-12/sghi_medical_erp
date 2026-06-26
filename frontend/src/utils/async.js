/**
 * Gestion async uniforme — évite les UI bloquées sans retour utilisateur.
 */
export async function runAsync(fn, { onError, onFinally } = {}) {
  try {
    return await fn()
  } catch (err) {
    const message = err?.error || err?.detail || err?.message || 'Erreur inattendue'
    if (onError) onError(message, err)
    return { success: false, error: message, _error: err }
  } finally {
    if (onFinally) onFinally()
  }
}

export function apiErrorMessage(err, fallback = 'Erreur réseau') {
  if (!err) return fallback
  if (typeof err === 'string') return err
  return err.error || err.detail || err.message || fallback
}
