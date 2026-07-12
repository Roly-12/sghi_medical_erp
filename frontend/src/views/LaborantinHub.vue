<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Laboratoire — Laborantin</h1>
      <p class="sghi-page-subtitle">Prélèvements, échantillons, saisie des résultats et inventaire réactifs.</p>
    </div>

    <!-- KPIs -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div v-for="kpi in kpis" :key="kpi.label" class="sghi-card p-4 border-l-4" :class="kpi.border">
        <p class="text-xs text-sghi-muted dark:text-gray-400">{{ kpi.label }}</p>
        <p class="sghi-title-responsive dark:text-white" :class="kpi.color">{{ kpi.value }}</p>
      </div>
    </div>

    <!-- Graphiques rapides -->
    <RoleStatsCharts role="LABORANTIN" :stats="stats" />

    <!-- Navigation -->
    <div class="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
      <router-link
        v-for="card in cards"
        :key="card.to"
        :to="card.to"
        class="sghi-card sghi-card-hover p-4 sm:p-6 block"
      >
        <div class="w-11 h-11 rounded-xl bg-teal-50 dark:bg-teal-900/30 text-sghi-teal dark:text-teal-400 flex items-center justify-center mb-4">
          <span class="material-symbols-outlined">{{ card.icon }}</span>
        </div>
        <h3 class="font-display font-semibold text-sghi-ink dark:text-white">{{ card.title }}</h3>
        <p class="text-sm text-sghi-muted dark:text-gray-400 mt-1">{{ card.desc }}</p>
      </router-link>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getLaborantinKPIs, formatApiError } from '../api'
import { notifyError } from '../utils/notify'
import RoleStatsCharts from '../components/RoleStatsCharts.vue'

const stats = ref({})
const kpis = ref([
  { label: 'En attente', value: '—', border: 'border-l-yellow-500', color: 'text-yellow-600 dark:text-yellow-400' },
  { label: 'En cours', value: '—', border: 'border-l-blue-500', color: 'text-blue-600 dark:text-blue-400' },
  { label: 'Terminés', value: '—', border: 'border-l-green-500', color: 'text-green-600 dark:text-green-400' },
  { label: 'Urgents', value: '—', border: 'border-l-red-500', color: 'text-red-600 dark:text-red-400' },
])

const cards = [
  { to: '/laboratoire/laborantin/samples', icon: 'inventory_2', title: 'Échantillons', desc: 'File d\'attente et priorités.' },
  { to: '/laboratory?tab=nouveau', icon: 'add_circle', title: 'Nouvel examen', desc: 'Prescrire une analyse.' },
  { to: '/laboratory?tab=types', icon: 'category', title: 'Types d\'examens', desc: 'NFS, glycémie, catalogues…' },
  { to: '/laboratoire/laborantin/results', icon: 'science', title: 'Saisie résultats', desc: 'Entrer et contrôler les résultats.' },
  { to: '/laboratoire/laborantin/inventory', icon: 'biotech', title: 'Inventaire', desc: 'Réactifs et consommables.' },
  { to: '/notifications', icon: 'notifications', title: 'Notifications', desc: 'Alertes et messages.' },
]

onMounted(async () => {
  try {
    const data = await getLaborantinKPIs()
    if (data) {
      stats.value = {
        en_attente: data.pending_samples ?? data.en_attente ?? 0,
        en_cours: data.in_progress ?? data.en_cours ?? 0,
        termines: data.completed ?? data.termines ?? 0,
        pending_samples: data.pending_samples ?? 0,
        in_progress: data.in_progress ?? 0,
        completed: data.completed ?? 0,
        nb_examens_total: data.total_orders ?? 0,
      }
      kpis.value[0].value = data.pending_samples ?? data.en_attente ?? '0'
      kpis.value[1].value = data.in_progress ?? data.en_cours ?? '0'
      kpis.value[2].value = data.completed ?? data.termines ?? '0'
      kpis.value[3].value = data.urgent_alerts ?? data.urgents ?? '0'
    }
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible de charger les indicateurs laborantin.'))
  }
})
</script>