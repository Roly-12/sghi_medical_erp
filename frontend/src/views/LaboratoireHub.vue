<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Laboratoire - Biologiste</h1>
      <p class="sghi-page-subtitle">Validation des résultats, audit trail et supervision des analyses.</p>
    </div>

    <!-- Stats Biologiste -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4 border-l-4 border-l-purple-500">
        <p class="text-xs text-sghi-muted">À valider</p>
        <p class="text-2xl font-bold text-purple-600">{{ stats.aValider }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-green-500">
        <p class="text-xs text-sghi-muted">Validés</p>
        <p class="text-2xl font-bold text-green-600">{{ stats.valides }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-yellow-500">
        <p class="text-xs text-sghi-muted">En attente</p>
        <p class="text-2xl font-bold text-yellow-600">{{ stats.enAttente }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-blue-500">
        <p class="text-xs text-sghi-muted">Taux validation</p>
        <p class="text-2xl font-bold text-blue-600">{{ stats.taux }}%</p>
      </div>
    </div>

    <!-- Graphiques Biologiste -->
    <RoleStatsCharts role="BIOLOGISTE" :stats="stats" />

    <!-- Cartes -->
    <div class="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
      <router-link
        v-for="card in cards"
        :key="card.to"
        :to="card.to"
        class="sghi-card sghi-card-hover p-4 sm:p-6 group block"
      >
        <div class="w-11 h-11 rounded-xl bg-blue-50 text-blue-700 flex items-center justify-center mb-4">
          <span class="material-symbols-outlined">{{ card.icon }}</span>
        </div>
        <h3 class="font-display font-semibold text-sghi-ink">{{ card.title }}</h3>
        <p class="text-sm text-sghi-muted mt-1">{{ card.desc }}</p>
      </router-link>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getExamensEnAttente, getExamensStats, formatApiError } from '../api'
import { notifyError } from '../utils/notify'
import RoleStatsCharts from '../components/RoleStatsCharts.vue'

const stats = ref({ aValider: 0, valides: 0, enAttente: 0, taux: 0 })

const cards = [
  { to: '/laboratoire/laborantin', icon: 'dashboard', title: 'Tableau de bord', desc: 'Vue d\'ensemble & TAT.' },
  { to: '/laboratoire/laborantin/samples', icon: 'inventory_2', title: 'Prélèvements', desc: 'File d\'attente & priorités.' },
  { to: '/laboratoire/laborantin/inventory', icon: 'biotech', title: 'Inventaire', desc: 'Réactifs & conditions de stockage.' },
  { to: '/laboratoire/laborantin/results', icon: 'science', title: 'Saisie résultats', desc: 'Saisie & contrôle qualité.' },
]

onMounted(async () => {
  try {
    const [attente, examensStats] = await Promise.all([
      getExamensEnAttente(),
      getExamensStats(),
    ])
    stats.value.aValider = attente.length || 0
    stats.value.enAttente = attente.filter(e => e.statut === 'EN_COURS' || e.statut === 'PRESCRIT').length || 0
    stats.value.valides = examensStats?.valides || 0
    stats.value.taux = examensStats?.taux || 0
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible de charger les statistiques laboratoire.'))
  }
})
</script>