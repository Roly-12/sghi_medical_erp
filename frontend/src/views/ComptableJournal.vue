<template>
  <div class="space-y-6">
    <div>
      <h1 class="sghi-page-title">Journal comptable</h1>
      <p class="sghi-page-subtitle">Écritures immuables — consultation seule.</p>
    </div>

    <!-- Stats -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Total entrées</p>
        <p class="text-2xl font-bold text-green-600 dark:text-green-400">{{ stats.totalEntrees }}</p>
      </div>
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Total sorties</p>
        <p class="text-2xl font-bold text-red-600 dark:text-red-400">{{ stats.totalSorties }}</p>
      </div>
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Solde</p>
        <p class="text-2xl font-bold text-blue-600 dark:text-blue-400">{{ formatMoney(stats.solde) }}</p>
      </div>
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Total écritures</p>
        <p class="text-2xl font-bold text-purple-600 dark:text-purple-400">{{ journal.length }}</p>
      </div>
    </div>

    <!-- Tableau -->
    <div class="sghi-card overflow-x-auto">
      <table class="w-full text-sm">
        <thead class="bg-sghi-sand/60 dark:bg-slate-800 text-sghi-muted dark:text-gray-400 text-xs uppercase">
          <tr>
            <th class="text-left p-3">Date</th>
            <th class="text-left p-3">Type</th>
            <th class="text-left p-3">Libellé</th>
            <th class="text-left p-3">Montant</th>
            <th class="text-left p-3">Référence</th>
            <th class="text-left p-3">Hash</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="j in journal" :key="j.reference" class="border-t border-sghi-border dark:border-gray-700">
            <td class="p-3 dark:text-gray-300">{{ formatDate(j.date_ecriture) }}</td>
            <td class="p-3">
              <span :class="[
                'px-2 py-1 rounded-full text-xs',
                j.type_ecriture === 'CREDIT' ? 'bg-green-100 text-green-800 dark:bg-green-900/30 dark:text-green-400' :
                'bg-red-100 text-red-800 dark:bg-red-900/30 dark:text-red-400'
              ]">
                {{ j.type_ecriture }}
              </span>
            </td>
            <td class="p-3 dark:text-gray-300">{{ j.libelle }}</td>
            <td class="p-3 font-medium dark:text-gray-300">{{ formatMoney(j.montant) }}</td>
            <td class="p-3 text-sghi-muted dark:text-gray-400">{{ j.reference }}</td>
            <td class="p-3 font-mono text-xs text-sghi-muted dark:text-gray-500 truncate max-w-32">{{ j.hash_integrite || '—' }}</td>
          </tr>
          <tr v-if="!journal.length">
            <td colspan="6" class="p-8 text-center text-sghi-muted dark:text-gray-400">Journal vide</td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- Export -->
    <div class="flex justify-end">
      <button @click="exportJournal" class="sghi-btn-primary">
        <span class="material-symbols-outlined text-sm">download</span>
        Exporter CSV
      </button>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { getJournalComptable } from '../api'
import { formatFCFA } from '../utils/money'
import { notifySuccess } from '../utils/notify'

const formatMoney = formatFCFA
const journal = ref([])

const formatDate = (d) => d ? new Date(d).toLocaleString('fr-FR') : '—'

const stats = computed(() => {
  const totalEntrees = journal.value
    .filter(j => j.type_ecriture === 'CREDIT')
    .reduce((s, j) => s + (j.montant || 0), 0)
  
  const totalSorties = journal.value
    .filter(j => j.type_ecriture === 'DEBIT')
    .reduce((s, j) => s + (j.montant || 0), 0)
  
  return {
    totalEntrees,
    totalSorties,
    solde: totalEntrees - totalSorties,
  }
})

const exportJournal = () => {
  // Simulation d'export
  notifySuccess('Export CSV en cours...')
}

onMounted(async () => {
  try {
    journal.value = await getJournalComptable(100)
  } catch {
    journal.value = []
  }
})
</script>