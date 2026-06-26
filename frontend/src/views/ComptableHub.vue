<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Comptabilité CHU</h1>
      <p class="sghi-page-subtitle">Enregistrement des paiements espèces et suivi des encaissements.</p>
    </div>

    <!-- Stats Cards -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4 border-l-4 border-l-amber-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Factures en attente</p>
        <p class="text-2xl font-bold text-amber-600 dark:text-amber-400">{{ stats.enAttente }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-green-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Payées aujourd'hui</p>
        <p class="text-2xl font-bold text-green-600 dark:text-green-400">{{ stats.payeesJour }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-blue-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Encaissements espèces</p>
        <p class="text-2xl font-bold text-blue-600 dark:text-blue-400">{{ formatMoney(stats.especes) }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-purple-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Mobile (MTN/Airtel)</p>
        <p class="text-2xl font-bold text-purple-600 dark:text-purple-400">{{ formatMoney(stats.mobile) }}</p>
      </div>
    </div>

    <!-- Cartes de navigation -->
    <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
      <router-link
        v-for="card in cards"
        :key="card.to"
        :to="card.to"
        class="sghi-card sghi-card-hover p-6 block"
      >
        <div class="w-11 h-11 rounded-xl bg-amber-50 dark:bg-amber-900/30 text-amber-700 dark:text-amber-400 flex items-center justify-center mb-4">
          <span class="material-symbols-outlined">{{ card.icon }}</span>
        </div>
        <h3 class="font-display font-semibold text-sghi-ink dark:text-white">{{ card.title }}</h3>
        <p class="text-sm text-sghi-muted dark:text-gray-400 mt-1">{{ card.desc }}</p>
      </router-link>
    </div>

    <!-- Dernières transactions -->
    <div class="sghi-card p-5">
      <h3 class="font-semibold text-sghi-ink dark:text-white mb-4">Dernières transactions</h3>
      <div v-if="dernieresTransactions.length === 0" class="text-center py-4 text-sghi-muted dark:text-gray-400">
        Aucune transaction récente
      </div>
      <div v-else class="space-y-3">
        <div v-for="t in dernieresTransactions" :key="t.id" class="flex justify-between items-center border-b dark:border-gray-700 pb-2">
          <div>
            <p class="font-medium text-sghi-ink dark:text-white">{{ t.patient }}</p>
            <p class="text-xs text-sghi-muted dark:text-gray-400">{{ t.mode_paiement }} - {{ formatDate(t.date_paiement) }}</p>
          </div>
          <p class="font-bold text-green-600 dark:text-green-400">{{ formatMoney(t.montant) }}</p>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getFactures, getJournalComptable, getPaiements } from '../api'
import { formatFCFA } from '../utils/money'

const formatMoney = formatFCFA
const stats = ref({ enAttente: 0, payeesJour: 0, especes: 0, mobile: 0 })
const dernieresTransactions = ref([])

const cards = [
  { to: '/comptabilite/paiements', icon: 'payments', title: 'Paiements espèces', desc: 'Enregistrer un règlement patient au guichet.' },
  { to: '/comptabilite/journal', icon: 'menu_book', title: 'Journal comptable', desc: 'Écritures et traçabilité.' },
  { to: '/billing', icon: 'receipt_long', title: 'Factures', desc: 'Consultation des factures en attente.' },
]

const formatDate = (date) => date ? new Date(date).toLocaleDateString('fr-FR') : '—'

onMounted(async () => {
  try {
    const [factures, journal] = await Promise.all([
      getFactures(),
      getJournalComptable(50)
    ])
    
    stats.value.enAttente = factures.filter(f => f.montant_restant > 0).length
    
    const today = new Date().toDateString()
    stats.value.payeesJour = factures.filter(f => 
      f.statut === 'PAYEE' && new Date(f.date_creation).toDateString() === today
    ).length
    
    stats.value.especes = journal
      .filter(j => j.type_ecriture?.includes('ESPECES') || j.libelle?.includes('Espèces'))
      .reduce((s, j) => s + (j.montant || 0), 0)
    
    stats.value.mobile = journal
      .filter(j => ['MTN', 'AIRTEL', 'ORANGE'].some(m => (j.reference || '').includes(m) || (j.libelle || '').includes(m)))
      .reduce((s, j) => s + (j.montant || 0), 0)
    
    // Dernières transactions
    const paiements = await getPaiements()
    dernieresTransactions.value = (paiements || []).slice(0, 5)
  } catch (_) {
    stats.value = { enAttente: 0, payeesJour: 0, especes: 0, mobile: 0 }
  }
})
</script>