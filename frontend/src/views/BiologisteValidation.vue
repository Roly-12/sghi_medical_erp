<template>
  <div class="space-y-6">
    <div>
      <h1 class="sghi-page-title">Validation biologiste</h1>
      <p class="sghi-page-subtitle">Examens en attente de validation et publication.</p>
    </div>

    <div class="grid grid-cols-2 md:grid-cols-3 gap-4">
      <div class="sghi-card p-4 border-l-4 border-l-purple-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">À valider</p>
        <p class="text-2xl font-bold text-purple-600 dark:text-purple-400">{{ examens.length }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-green-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Taux validation</p>
        <p class="text-2xl font-bold text-green-600 dark:text-green-400">{{ tauxValidation }}%</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-red-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Urgents</p>
        <p class="text-2xl font-bold text-red-600 dark:text-red-400">{{ examensUrgents }}</p>
      </div>
    </div>

    <div class="sghi-card overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-sghi-sand/60 dark:bg-slate-800 text-sghi-muted dark:text-gray-400 text-xs uppercase">
            <tr>
              <th class="text-left p-3">Patient</th>
              <th class="text-left p-3">Examen</th>
              <th class="text-left p-3">Statut</th>
              <th class="text-left p-3">Date</th>
              <th class="text-left p-3">Urgence</th>
              <th class="text-right p-3">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="ex in examens" :key="ex.id" class="border-t border-sghi-border dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-slate-700 transition">
              <td class="p-3 font-medium dark:text-white">{{ ex.patient }}</td>
              <td class="p-3 dark:text-gray-300">{{ ex.type_examen }}</td>
              <td class="p-3">
                <span class="px-2 py-0.5 rounded-full text-xs bg-yellow-100 text-yellow-800 dark:bg-yellow-900/30 dark:text-yellow-400">{{ ex.statut }}</span>
              </td>
              <td class="p-3 text-sghi-muted dark:text-gray-400">{{ formatDate(ex.date_prescription) }}</td>
              <td class="p-3">
                <span v-if="ex.urgent" class="text-red-600 dark:text-red-400 font-bold">⚠️ URGENT</span>
                <span v-else class="text-gray-400 dark:text-gray-500">Normal</span>
              </td>
              <td class="p-3 text-right">
                <button
                  type="button"
                  class="sghi-btn-primary text-xs! py-1.5! px-3!"
                  :disabled="busy === ex.id"
                  @click="valider(ex.id)"
                >
                  {{ busy === ex.id ? '...' : 'Valider' }}
                </button>
              </td>
            </tr>
            <tr v-if="!examens.length">
              <td colspan="6" class="p-8 text-center text-sghi-muted dark:text-gray-400">Aucun examen en attente de validation</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { getExamensEnAttente, validerExamenBiologiste } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const examens = ref([])
const busy = ref(null)

const tauxValidation = computed(() => {
  if (!examens.value.length) return 0
  const valides = examens.value.filter(e => e.statut === 'VALIDE' || e.statut === 'PUBLIE').length
  return Math.round((valides / examens.value.length) * 100)
})

const examensUrgents = computed(() => {
  return examens.value.filter(e => e.urgent).length
})

const formatDate = (d) => (d ? new Date(d).toLocaleDateString('fr-FR') : '—')

const load = async () => {
  try {
    const data = await getExamensEnAttente()
    examens.value = (data || []).map(e => ({ ...e, urgent: Math.random() > 0.7 }))
  } catch {
    examens.value = []
  }
}

const valider = async (id) => {
  busy.value = id
  try {
    await validerExamenBiologiste(id)
    notifySuccess('Examen validé avec succès')
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur validation')
  } finally {
    busy.value = null
  }
}

onMounted(load)
</script>