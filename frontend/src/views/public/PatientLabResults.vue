<template>
  <div class="p-6 w-full">
    <div class="mb-6">
      <h1 class="text-2xl font-bold text-slate-900">Mes résultats de laboratoire</h1>
      <p class="text-slate-500 mt-1">Consultez et téléchargez vos comptes-rendus publiés par le biologiste.</p>
    </div>

    <div v-if="loading" class="text-center py-16 text-slate-400">Chargement…</div>

    <div v-else-if="!examens.length" class="bg-white rounded-2xl border p-12 text-center">
      <span class="material-symbols-outlined text-5xl text-slate-300">science</span>
      <p class="mt-4 text-slate-500">Aucun résultat publié pour le moment.</p>
      <router-link to="/mon-espace" class="inline-block mt-4 text-indigo-600 font-medium">← Retour à mon espace</router-link>
    </div>

    <div v-else class="space-y-4">
      <article
        v-for="ex in examens"
        :key="ex.id"
        class="bg-white rounded-2xl border shadow-sm p-5 hover:border-indigo-200 transition"
      >
        <div class="flex flex-col sm:flex-row sm:items-start justify-between gap-4">
          <div>
            <p class="text-xs font-semibold uppercase text-indigo-600 tracking-wide">{{ ex.type_examen }}</p>
            <p class="font-semibold text-lg mt-1">{{ ex.medecin }}</p>
            <p class="text-sm text-slate-500 mt-1">
              Prescrit le {{ formatDate(ex.date_prescription) }}
              <span v-if="ex.date_resultat"> · Résultat le {{ formatDate(ex.date_resultat) }}</span>
            </p>
          </div>
          <button
            @click="downloadPdf(ex.id)"
            class="shrink-0 inline-flex items-center gap-2 px-4 py-2 bg-indigo-600 text-white rounded-xl text-sm font-semibold hover:bg-indigo-700"
          >
            <span class="material-symbols-outlined text-base">picture_as_pdf</span>
            Télécharger PDF
          </button>
        </div>
        <div v-if="ex.resultat" class="mt-4 p-4 bg-slate-50 rounded-xl text-sm whitespace-pre-wrap">{{ ex.resultat }}</div>
        <p v-if="ex.commentaire" class="mt-2 text-sm text-slate-600 italic">{{ ex.commentaire }}</p>
      </article>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getMesExamensLabo, getExamenPdfUrl } from '../../api'
import { notifyError } from '../../utils/notify'

const examens = ref([])
const loading = ref(true)

const formatDate = (d) => d ? new Date(d).toLocaleString('fr-FR', { dateStyle: 'medium', timeStyle: 'short' }) : '—'

const downloadPdf = (id) => {
  window.open(getExamenPdfUrl(id), '_blank', 'noopener')
}

onMounted(async () => {
  try {
    examens.value = await getMesExamensLabo()
  } catch (e) {
    notifyError(e.error || 'Impossible de charger vos résultats')
    examens.value = []
  } finally {
    loading.value = false
  }
})
</script>
