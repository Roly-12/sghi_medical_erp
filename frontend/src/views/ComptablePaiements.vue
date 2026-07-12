<template>
  <div class="space-y-6">
    <div>
      <h1 class="sghi-page-title">Enregistrement des paiements</h1>
      <p class="sghi-page-subtitle">Enregistrement rapide avec plusieurs modes de paiement — reçu de consultation obligatoire pour les paiements mobiles.</p>
    </div>

    <div class="sghi-card p-4 sm:p-5">
      <div class="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
        <div>
          <h2 class="text-lg font-semibold dark:text-white">Ajouter une transaction</h2>
          <p class="text-sm text-sghi-muted dark:text-gray-400">Choisissez un mode de paiement pour enregistrer une transaction rapidement.</p>
        </div>
        <div class="flex flex-wrap gap-2">
          <button
            v-for="option in paiementOptions"
            :key="option.value"
            @click="openModal(null, option.value)"
            :class="[
              'px-3 py-2 rounded-full font-semibold transition text-sm',
              modePaiement === option.value
                ? option.activeClass
                : 'bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300'
            ]"
          >
            + {{ option.label }}
          </button>
        </div>
      </div>
    </div>

    <!-- Liste des factures -->
    <div class="sghi-card overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-sghi-sand/60 dark:bg-slate-800 text-sghi-muted dark:text-gray-400 text-xs uppercase">
            <tr>
              <th class="text-left p-3">N° Facture</th>
              <th class="text-left p-3">Patient</th>
              <th class="text-left p-3">Reste</th>
              <th class="text-left p-3">Statut</th>
              <th class="text-right p-3">Action</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="f in facturesEnAttente" :key="f.id" class="border-t border-sghi-border dark:border-gray-700">
              <td class="p-3 font-mono text-xs dark:text-gray-300">{{ f.numero_facture }}</td>
              <td class="p-3 dark:text-gray-300">{{ f.patient }}</td>
              <td class="p-3 font-semibold text-red-600 dark:text-red-400">{{ formatMoney(f.montant_restant) }}</td>
              <td class="p-3 dark:text-gray-300">
                <span :class="[
                  'px-2 py-1 rounded-full text-xs',
                  f.statut === 'PAYEE' ? 'bg-green-100 text-green-800 dark:bg-green-900/30 dark:text-green-400' :
                  f.statut === 'EN_ATTENTE' ? 'bg-yellow-100 text-yellow-800 dark:bg-yellow-900/30 dark:text-yellow-400' :
                  'bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300'
                ]">
                  {{ f.statut }}
                </span>
              </td>
              <td class="p-3 text-right">
                <button
                  type="button"
                  class="sghi-btn-primary text-xs! py-1.5! px-3!"
                  @click="openModal(f)"
                  :disabled="f.montant_restant <= 0"
                >
                  Enregistrer
                </button>
              </td>
            </tr>
            <tr v-if="!facturesEnAttente.length">
              <td colspan="5" class="p-8 text-center text-sghi-muted dark:text-gray-400">
                Aucune facture en attente de paiement
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Modal Paiement -->
    <div v-if="showModal" class="fixed inset-0 modal-overlay flex items-center justify-center z-50 p-4" @click.self="showModal = false">
      <div class="sghi-card w-full max-w-md p-4 sm:p-6 dark:bg-slate-900">
        <h2 class="font-display text-xl font-bold dark:text-white mb-2">
          {{ currentPaymentTitle }}
        </h2>
        <p class="text-sm text-sghi-muted dark:text-gray-400 mb-4">
          Facture {{ selected?.numero_facture }} — reste {{ formatMoney(selected?.montant_restant) }}
        </p>

        <!-- Vérification reçu de consultation -->
        <div v-if="modePaiement !== 'ESPECES'" class="mb-4 p-3 bg-amber-50 dark:bg-amber-900/20 rounded-lg border border-amber-200 dark:border-amber-800">
          <p class="text-sm font-semibold text-amber-800 dark:text-amber-400">
            ⚠️ Reçu de consultation obligatoire
          </p>
          <p class="text-xs text-amber-700 dark:text-amber-500 mt-1">
            Seul un patient ayant consulté peut effectuer ce paiement.
          </p>
        </div>

        <form @submit.prevent="submit" class="space-y-4">
          <div>
            <label class="block text-sm font-medium dark:text-gray-300 mb-1">Facture concernée</label>
            <select v-model="selectedInvoiceId" class="sghi-input dark:bg-slate-800 dark:text-white" @change="onInvoiceChange">
              <option :value="null">Sélectionner une facture</option>
              <option v-for="facture in facturesEnAttente" :key="facture.id" :value="facture.id">
                {{ facture.numero_facture }} — {{ facture.patient }} (reste {{ formatMoney(facture.montant_restant) }})
              </option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium dark:text-gray-300 mb-1">Montant (FCFA)</label>
            <input
              v-model.number="montant"
              type="number"
              step="1"
              min="1"
              class="sghi-input dark:bg-slate-800 dark:text-white"
              :max="selected?.montant_restant"
              required
            />
          </div>

          <div v-if="modePaiement === 'MOBILE'" class="space-y-3">
            <div>
              <label class="block text-sm font-medium dark:text-gray-300 mb-1">Numéro de téléphone</label>
              <input
                v-model="telephone"
                type="tel"
                placeholder="06 12 34 56 78"
                class="sghi-input dark:bg-slate-800 dark:text-white"
                required
              />
            </div>
            <div>
              <label class="block text-sm font-medium dark:text-gray-300 mb-1">Opérateur</label>
              <select v-model="operateur" class="sghi-input dark:bg-slate-800 dark:text-white" required>
                <option value="">Sélectionner</option>
                <option value="MTN">MTN Mobile Money</option>
                <option value="AIRTEL">Airtel Money</option>
                <option value="ORANGE">Orange Money</option>
              </select>
            </div>
            <div>
              <label class="block text-sm font-medium dark:text-gray-300 mb-1">Code de confirmation (4 chiffres)</label>
              <PasswordInput
                v-model="codeConfirmation"
                maxlength="4"
                input-class="sghi-input dark:bg-slate-800 dark:text-white text-center text-xl tracking-widest"
                placeholder="****"
                required
              />
            </div>
          </div>

          <div v-if="modePaiement === 'CARTE'" class="space-y-3">
            <div>
              <label class="block text-sm font-medium dark:text-gray-300 mb-1">Numéro de carte</label>
              <input v-model="cardNumber" type="text" inputmode="numeric" placeholder="0000 0000 0000 0000" class="sghi-input dark:bg-slate-800 dark:text-white" required />
            </div>
            <div class="flex gap-2">
              <div class="flex-1">
                <label class="block text-sm font-medium dark:text-gray-300 mb-1">Mois (MM)</label>
                <input v-model="cardExpMonth" type="text" maxlength="2" placeholder="MM" class="sghi-input dark:bg-slate-800 dark:text-white" required />
              </div>
              <div class="flex-1">
                <label class="block text-sm font-medium dark:text-gray-300 mb-1">Année (AA)</label>
                <input v-model="cardExpYear" type="text" maxlength="2" placeholder="AA" class="sghi-input dark:bg-slate-800 dark:text-white" required />
              </div>
              <div class="w-28">
                <label class="block text-sm font-medium dark:text-gray-300 mb-1">CVV</label>
                <PasswordInput
                  v-model="cardCvv"
                  maxlength="4"
                  input-class="sghi-input dark:bg-slate-800 dark:text-white text-center"
                  placeholder="•••"
                  required
                />
              </div>
            </div>
          </div>

          <div v-if="modePaiement === 'VIREMENT'" class="space-y-3">
            <div>
              <label class="block text-sm font-medium dark:text-gray-300 mb-1">IBAN / Numéro de compte</label>
              <input v-model="iban" type="text" placeholder="FR76 3000 6000 0112 3456 7890 189" class="sghi-input dark:bg-slate-800 dark:text-white" required />
            </div>
            <div>
              <label class="block text-sm font-medium dark:text-gray-300 mb-1">BIC / SWIFT</label>
              <input v-model="bic" type="text" placeholder="BIC" class="sghi-input dark:bg-slate-800 dark:text-white" />
            </div>
            <div>
              <label class="block text-sm font-medium dark:text-gray-300 mb-1">Référence bancaire</label>
              <input v-model="bankReference" type="text" placeholder="Référence virement" class="sghi-input dark:bg-slate-800 dark:text-white" />
            </div>
          </div>

          <div class="flex flex-wrap gap-2 justify-end">
            <button type="button" class="sghi-btn-ghost dark:text-gray-300" @click="showModal = false">Annuler</button>
            <button type="submit" class="sghi-btn-primary" :disabled="loading">
              {{ loading ? 'Enregistrement…' : 'Enregistrer le paiement' }}
            </button>
          </div>
        </form>
      </div>
    </div>

    <!-- Modal Confirmation Mobile -->
    <div v-if="showConfirmation" class="fixed inset-0 modal-overlay flex items-center justify-center z-50 p-4" @click.self="showConfirmation = false">
      <div class="sghi-card w-full max-w-md p-4 sm:p-6 dark:bg-slate-900">
        <div class="text-center mb-6">
          <span class="material-symbols-outlined text-5xl text-purple-600">smartphone</span>
          <h2 class="font-display text-xl font-bold dark:text-white mt-2">Confirmation paiement</h2>
        </div>
        <p class="text-center text-sghi-muted dark:text-gray-400 mb-4">
          Mr/Mme <strong class="text-sghi-ink dark:text-white">{{ confirmationPatient }}</strong>,<br>
          voulez-vous approuver le paiement de <strong class="text-purple-600">{{ formatMoney(confirmationMontant) }}</strong> ?
        </p>
        <div class="flex gap-3">
          <button class="sghi-btn-ghost flex-1" @click="showConfirmation = false">Non</button>
          <button class="sghi-btn-primary flex-1" @click="confirmMobilePayment">Oui</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { getFactures, addPaiement } from '../api'
import { formatFCFA } from '../utils/money'
import { notifySuccess, notifyError } from '../utils/notify'
import PasswordInput from '../components/PasswordInput.vue'

const formatMoney = formatFCFA
const factures = ref([])
const showModal = ref(false)
const showConfirmation = ref(false)
const selected = ref(null)
const montant = ref(0)
const loading = ref(false)
const modePaiement = ref('ESPECES')
const selectedInvoiceId = ref(null)
const paiementOptions = [
  { value: 'ESPECES', label: 'Paiement', activeClass: 'bg-blue-600 text-white' },
  { value: 'CARTE', label: 'Carte', activeClass: 'bg-slate-700 text-white' },
  { value: 'VIREMENT', label: 'Virement', activeClass: 'bg-emerald-700 text-white' },
  { value: 'MOBILE', label: 'Mobile', activeClass: 'bg-purple-600 text-white' },
]

const currentPaymentTitle = computed(() => {
  const mapping = {
    ESPECES: 'Paiement',
    CARTE: 'Paiement carte',
    VIREMENT: 'Paiement virement',
    MOBILE: 'Paiement mobile',
  }
  return mapping[modePaiement.value] || 'Paiement'
})

// Mobile Money
const telephone = ref('')
const operateur = ref('')
const codeConfirmation = ref('')
// Card / bank fields
const cardNumber = ref('')
const cardExpMonth = ref('')
const cardExpYear = ref('')
const cardCvv = ref('')
const iban = ref('')
const bic = ref('')
const bankReference = ref('')
const confirmationPatient = ref('')
const confirmationMontant = ref(0)

const facturesEnAttente = computed(() => factures.value.filter(f => f.montant_restant > 0))

const load = async () => {
  try {
    const data = await getFactures(1, 100)
    factures.value = data.items || []
  } catch {
    factures.value = []
  }
}

const openModal = (f = null, selectedMode = modePaiement.value) => {
  modePaiement.value = selectedMode
  selected.value = f
  selectedInvoiceId.value = f?.id ?? null
  montant.value = f?.montant_restant || 0
  telephone.value = ''
  operateur.value = ''
  codeConfirmation.value = ''
  // reset card / bank fields
  cardNumber.value = ''
  cardExpMonth.value = ''
  cardExpYear.value = ''
  cardCvv.value = ''
  iban.value = ''
  bic.value = ''
  bankReference.value = ''
  showModal.value = true
}

const onInvoiceChange = () => {
  const invoice = factures.value.find((item) => item.id === Number(selectedInvoiceId.value)) || null
  selected.value = invoice
  montant.value = invoice?.montant_restant || 0
}

const submit = async () => {
  if (!selected.value) {
    notifyError('Sélectionnez d’abord une facture')
    return
  }
  
  if (modePaiement.value === 'MOBILE') {
    confirmationPatient.value = selected.value.patient
    confirmationMontant.value = montant.value
    showModal.value = false
    showConfirmation.value = true
    return
  }

  // Validation spécifique par mode
  if (modePaiement.value === 'CARTE') {
    if (!cardNumber.value || cardNumber.value.replace(/\s+/g, '').length < 13) {
      notifyError('Numéro de carte invalide')
      return
    }
    if (!cardExpMonth.value || Number(cardExpMonth.value) < 1 || Number(cardExpMonth.value) > 12) {
      notifyError('Mois d\'expiration invalide')
      return
    }
    if (!cardExpYear.value || cardExpYear.value.length !== 2) {
      notifyError('Année d\'expiration invalide (AA)')
      return
    }
    if (!cardCvv.value || (cardCvv.value.length !== 3 && cardCvv.value.length !== 4)) {
      notifyError('CVV invalide')
      return
    }
  }

  if (modePaiement.value === 'VIREMENT') {
    if (!iban.value) {
      notifyError('IBAN ou numéro de compte requis')
      return
    }
  }

  loading.value = true
  try {
    const payload = {
      montant: montant.value,
      mode_paiement: modePaiement.value,
      reference: modePaiement.value === 'CARTE' ? `CARTE-${cardNumber.value.slice(-4)}` : modePaiement.value === 'VIREMENT' ? (bankReference.value || 'VIREMENT') : 'ESPECES',
      payment_details: {}
    }
    if (modePaiement.value === 'CARTE') {
      payload.payment_details = {
        card_last4: cardNumber.value.replace(/\s+/g, '').slice(-4),
        exp_month: cardExpMonth.value,
        exp_year: cardExpYear.value,
      }
    }
    if (modePaiement.value === 'VIREMENT') {
      payload.payment_details = {
        iban: iban.value,
        bic: bic.value,
        reference: bankReference.value,
      }
    }

    await addPaiement(selected.value.id, payload)
    notifySuccess(`Paiement enregistré`)
    showModal.value = false
    // reset sensitive fields
    cardNumber.value = ''
    cardExpMonth.value = ''
    cardExpYear.value = ''
    cardCvv.value = ''
    iban.value = ''
    bic.value = ''
    bankReference.value = ''
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur enregistrement')
  } finally {
    loading.value = false
  }
}

const confirmMobilePayment = async () => {
  if (!selected.value || !codeConfirmation.value || codeConfirmation.value.length !== 4) {
    notifyError('Code de confirmation invalide (4 chiffres requis)')
    return
  }

  loading.value = true
  showConfirmation.value = false

  try {
    // Simulation d'envoi de SMS
    await new Promise(resolve => setTimeout(resolve, 1000))

    // Enregistrer le paiement
    await addPaiement(selected.value.id, {
      montant: montant.value,
      mode_paiement: operateur.value,
      reference: `${operateur.value}-${telephone.value}-${Date.now().toString().slice(-6)}`,
      code_confirmation: codeConfirmation.value,
    })

    notifySuccess(`Paiement ${operateur.value} Mobile Money validé`)
    showModal.value = false
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur paiement mobile')
  } finally {
    loading.value = false
  }
}

onMounted(load)
</script>