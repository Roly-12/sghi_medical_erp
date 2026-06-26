/** Format montant en Franc CFA (FCFA) — monnaie unique du système. */
export function formatFCFA(amount) {
  const n = Number(amount)
  const value = Number.isFinite(n) ? Math.round(n) : 0
  return `${value.toLocaleString('fr-FR')} FCFA`
}
