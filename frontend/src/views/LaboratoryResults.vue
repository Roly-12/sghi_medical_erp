<template>
  <div class="space-y-6">
    <div>
      <h1 class="sghi-page-title">Résultats d'analyses</h1>
      <p class="sghi-page-subtitle">Consultation et historique des examens validés ou publiés.</p>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <div class="lg:col-span-1 sghi-card overflow-hidden">
        <div class="p-4 border-b border-sghi-border">
          <h2 class="font-semibold">Examens disponibles</h2>
        </div>
        <div class="divide-y divide-sghi-border">
          <button
            v-for="examen in examens"
            :key="examen.id"
            type="button"
            class="w-full text-left p-4 hover:bg-sghi-sand/50 transition"
            :class="selectedExamen?.id === examen.id ? 'bg-sghi-teal-soft border-l-4 border-sghi-teal' : ''"
            @click="selectExamen(examen)"
          >
            <p class="font-medium">{{ examen.type_examen || examen.type_examen_nom }}</p>
            <p class="text-xs text-sghi-muted">{{ formatDate(examen.date_prescription) }}</p>
            <span :class="getStatusClass(examen.statut)" class="inline-block px-2 py-0.5 rounded-full text-xs mt-1">
              {{ getStatusText(examen.statut) }}
            </span>
          </button>
          <div v-if="!examens.length" class="p-8 text-center text-sghi-muted text-sm">
            Aucun examen validé ou publié
          </div>
        </div>
      </div>

      <div class="lg:col-span-2">
        <div v-if="selectedExamen" class="sghi-card overflow-hidden">
          <div class="p-6 border-b border-sghi-border">
            <div class="flex justify-between items-start gap-4">
              <div>
                <h2 class="text-xl font-bold">{{ selectedExamen.type_examen || selectedExamen.type_examen_nom }}</h2>
                <p class="text-sm text-sghi-muted">Prescrit le {{ formatDate(selectedExamen.date_prescription) }}</p>
              </div>
              <span :class="getStatusClass(selectedExamen.statut)" class="px-3 py-1 rounded-full text-sm font-medium shrink-0">
                {{ getStatusText(selectedExamen.statut) }}
              </span>
            </div>
          </div>

          <div v-if="resultat" class="p-6">
            <div class="mb-6">
              <h3 class="font-semibold mb-2">Résultat</h3>
              <div class="rounded-lg p-4 bg-sghi-sand/40 border border-sghi-border">
                <p class="whitespace-pre-wrap">{{ resultat.resultat }}</p>
              </div>
            </div>

            <div v-if="resultat.commentaire" class="mb-6">
              <h3 class="font-semibold mb-2">Commentaire du biologiste</h3>
              <div class="rounded-lg p-4 bg-sghi-teal-soft/40 border border-sghi-border">
                <p>{{ resultat.commentaire }}</p>
              </div>
            </div>

            <p class="text-sm text-sghi-muted">
              Validé le {{ formatDate(resultat.date_validation) }}
            </p>

            <div class="mt-6 flex gap-3 flex-wrap">
              <button type="button" class="sghi-btn-primary flex items-center gap-2" @click="downloadPDF(selectedExamen)">
                <span class="material-symbols-outlined text-sm">picture_as_pdf</span>
                Télécharger PDF
              </button>
            </div>
          </div>

          <div v-else-if="loadingResult" class="p-12 text-center text-sghi-muted">Chargement du résultat…</div>
          <div v-else class="p-12 text-center text-sghi-muted">
            <span class="material-symbols-outlined text-5xl mb-3 block">science</span>
            <p>Résultat non disponible pour cet examen</p>
          </div>
        </div>

        <div v-else class="sghi-card p-12 text-center text-sghi-muted">
          <span class="material-symbols-outlined text-5xl mb-3 block">folder_open</span>
          <p>Sélectionnez un examen pour voir les détails</p>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getExamens, getResultat } from '../api'

const examens = ref([])
const selectedExamen = ref(null)
const resultat = ref(null)
const loadingResult = ref(false)

const getStatusClass = (statut) => ({
  PRESCRIT: 'bg-yellow-100 text-yellow-800 dark:bg-yellow-900/30 dark:text-yellow-300',
  EN_COURS: 'bg-blue-100 text-blue-800 dark:bg-blue-900/30 dark:text-blue-300',
  ANALYSE: 'bg-purple-100 text-purple-800 dark:bg-purple-900/30 dark:text-purple-300',
  VALIDE: 'bg-green-100 text-green-800 dark:bg-green-900/30 dark:text-green-300',
  PUBLIE: 'bg-sghi-sand text-sghi-ink',
}[statut] || 'bg-sghi-sand text-sghi-ink')

const getStatusText = (statut) => ({
  PRESCRIT: 'Prescrit',
  EN_COURS: 'Prélèvement effectué',
  ANALYSE: 'En analyse',
  VALIDE: 'Validé',
  PUBLIE: 'Publié',
}[statut] || statut)

const formatDate = (date) => (date ? new Date(date).toLocaleDateString('fr-FR') : '—')

const selectExamen = async (examen) => {
  selectedExamen.value = examen
  resultat.value = null
  loadingResult.value = true
  try {
    resultat.value = await getResultat(examen.id)
  } catch {
    resultat.value = null
  } finally {
    loadingResult.value = false
  }
}

const downloadPDF = (examen) => {
  window.open(`/api/v1/laboratory/examens/${examen.id}/pdf`, '_blank')
}

onMounted(async () => {
  try {
    const response = await getExamens(1, 100)
    const data = response?.items || response || []
    examens.value = (Array.isArray(data) ? data : []).filter(e => e.statut === 'PUBLIE' || e.statut === 'VALIDE')
  } catch (error) {
    console.error('Erreur chargement:', error)
  }
})
</script>
