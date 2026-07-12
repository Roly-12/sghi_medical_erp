import { getSetupStatus } from '../api'

let cachedNeedsSetup = null

export function markSetupComplete() {
  cachedNeedsSetup = false
}

export function resetSetupCache() {
  cachedNeedsSetup = null
}

/** true = redirection vers /installation ; false = installation déjà faite */
export async function fetchNeedsSetup() {
  if (cachedNeedsSetup === false) return false
  try {
    const data = await getSetupStatus()
    cachedNeedsSetup = data?.needs_setup === true
    return cachedNeedsSetup
  } catch {
    cachedNeedsSetup = false
    return false
  }
}
