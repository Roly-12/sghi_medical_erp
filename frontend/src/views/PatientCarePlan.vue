<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold text-sghi-ink">Mon plan de soins</h2>
    <p class="text-sghi-ink-muted text-sm">
      Plans actifs prescrits par l'équipe infirmière — mêmes données que l'espace web.
    </p>

    <div v-if="loading" class="text-center py-12 text-slate-400">Chargement…</div>
    <div v-else-if="!plans.length" class="rounded-2xl border bg-white p-8 text-center text-slate-500">
      Aucun plan de soins actif pour le moment.
    </div>
    <div v-else class="grid gap-4">
      <div
        v-for="p in plans"
        :key="p.id"
        class="rounded-2xl border bg-white p-5 shadow-sm flex items-start gap-4"
      >
        <div class="w-12 h-12 rounded-xl bg-teal-50 text-sghi-teal flex items-center justify-center shrink-0">
          <span class="material-symbols-outlined">medication</span>
        </div>
        <div>
          <p class="font-semibold text-sghi-ink">{{ p.libelle }}</p>
          <p class="text-sm text-slate-500 mt-1">Toutes les {{ p.frequence_heures }} h</p>
          <p v-if="p.prochaine_dose" class="text-sm text-sghi-teal font-medium mt-2">
            Prochaine dose : {{ formatDate(p.prochaine_dose) }}
          </p>
        </div>
      </div>
    </div>

    <div v-if="tendances.labels?.length" class="rounded-2xl border bg-white p-6">
      <h3 class="font-semibold mb-4">Évolution de mes constantes</h3>
      <div class="grid gap-4 md:grid-cols-2">
        <VitalsChart title="Fréquence cardiaque" :labels="tendances.labels" :values="tendances.fc" />
        <VitalsChart title="Température °C" :labels="tendances.labels" :values="tendances.temp" />
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import VitalsChart from '../components/VitalsChart.vue'
import { getMesPlansSoin, getMesConstantesTendances } from '../api'

const plans = ref([])
const tendances = ref({ labels: [], fc: [], temp: [] })
const loading = ref(true)

const formatDate = (d) => (d ? new Date(d).toLocaleString('fr-FR', { dateStyle: 'short', timeStyle: 'short' }) : '—')

onMounted(async () => {
  try { plans.value = await getMesPlansSoin() } catch { plans.value = [] }
  try { tendances.value = await getMesConstantesTendances() } catch { tendances.value = { labels: [], fc: [], temp: [] } }
  loading.value = false
})
</script>
