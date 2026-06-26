<template>
  <div class="space-y-6">
    <div>
      <h1 class="sghi-page-title">Enregistrement des paiements</h1>
      <p class="sghi-page-subtitle">Espèces ou Mobile Money — reçu de consultation obligatoire.</p>
    </div>

    <!-- Mode de paiement -->
    <div class="flex gap-4 mb-4">
      <button
        @click="modePaiement = 'ESPECES'"
        :class="[
          'px-4 py-2 rounded-lg font-semibold transition',
          modePaiement === 'ESPECES' 
            ? 'bg-blue-600 text-white' 
            : 'bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300'
        ]"
      >
        💰 Espèces
      </button>
      <button
        @click="modePaiement = 'MOBILE'"
        :class="[
          'px-4 py-2 rounded-lg font-semibold transition',
          modePaiement === 'MOBILE' 
            ? 'bg-purple-600 text-white' 
            : 'bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300'
        ]"
      >
        📱 Mobile Money
      </button>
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
                  {{ modePaiement === 'ESPECES' ? 'Encaisser' : 'Payer mobile' }}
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
    <div v-if="showModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4" @click.self="showModal = false">
      <div class="sghi-card w-full max-w-md p-6 dark:bg-slate-900">
        <h2 class="font-display text-xl font-bold dark:text-white mb-2">
          {{ modePaiement === 'ESPECES' ? 'Paiement espèces' : 'Paiement Mobile Money' }}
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

          <!-- Mode Mobile Money -->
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
              <input
                v-model="codeConfirmation"
                type="password"
                maxlength="4"
                placeholder="****"
                class="sghi-input dark:bg-slate-800 dark:text-white text-center text-xl tracking-widest"
                required
              />
            </div>
          </div>

          <div class="flex gap-2 justify-end">
            <button type="button" class="sghi-btn-ghost dark:text-gray-300" @click="showModal = false">Annuler</button>
            <button type="submit" class="sghi-btn-primary" :disabled="loading">
              {{ loading ? 'Enregistrement…' : 'Confirmer' }}
            </button>
          </div>
        </form>
      </div>
    </div>

    <!-- Modal Confirmation Mobile -->
    <div v-if="showConfirmation" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4" @click.self="showConfirmation = false">
      <div class="sghi-card w-full max-w-md p-6 dark:bg-slate-900">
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

const formatMoney = formatFCFA
const factures = ref([])
const showModal = ref(false)
const showConfirmation = ref(false)
const selected = ref(null)
const montant = ref(0)
const loading = ref(false)
const modePaiement = ref('ESPECES')

// Mobile Money
const telephone = ref('')
const operateur = ref('')
const codeConfirmation = ref('')
const confirmationPatient = ref('')
const confirmationMontant = ref(0)

const facturesEnAttente = computed(() => factures.value.filter(f => f.montant_restant > 0))

const load = async () => {
  try {
    factures.value = await getFactures()
  } catch {
    factures.value = []
  }
}

const openModal = (f) => {
  selected.value = f
  montant.value = f.montant_restant
  telephone.value = ''
  operateur.value = ''
  codeConfirmation.value = ''
  showModal.value = true
}

const submit = async () => {
  if (!selected.value) return
  
  // Mode Mobile Money
  if (modePaiement.value === 'MOBILE') {
    // Simuler la confirmation
    confirmationPatient.value = selected.value.patient
    confirmationMontant.value = montant.value
    showModal.value = false
    showConfirmation.value = true
    return
  }

  // Mode Espèces
  loading.value = true
  try {
    await addPaiement(selected.value.id, {
      montant: montant.value,
      mode_paiement: 'ESPECES',
      reference: '',
    })
    notifySuccess('Paiement espèces enregistré')
    showModal.value = false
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