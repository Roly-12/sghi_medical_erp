<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Laboratoire — Biologiste</h1>
      <p class="sghi-page-subtitle">Validation des résultats, supervision des analyses et audit qualité.</p>
    </div>

    <!-- Stats -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4 border-l-4 border-l-purple-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">À valider</p>
        <p class="text-2xl font-bold text-purple-600 dark:text-purple-400">{{ stats.aValider }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-green-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Validés</p>
        <p class="text-2xl font-bold text-green-600 dark:text-green-400">{{ stats.valides }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-yellow-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">En cours</p>
        <p class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">{{ stats.enAttente }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-blue-500">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Taux validation</p>
        <p class="text-2xl font-bold text-blue-600 dark:text-blue-400">{{ stats.taux }}%</p>
      </div>
    </div>

    <!-- Graphiques -->
    <RoleStatsCharts role="BIOLOGISTE" :stats="stats" />

    <!-- Navigation -->
    <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
      <router-link
        v-for="card in cards"
        :key="card.to"
        :to="card.to"
        class="sghi-card sghi-card-hover p-6 group block"
      >
        <div class="w-11 h-11 rounded-xl bg-purple-50 dark:bg-purple-900/30 text-purple-700 dark:text-purple-300 flex items-center justify-center mb-4 group-hover:bg-purple-700 group-hover:text-white transition">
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
import { getExamensEnAttente, getExamens } from '../api'
import RoleStatsCharts from '../components/RoleStatsCharts.vue'

const stats = ref({ aValider: 0, valides: 0, enAttente: 0, taux: 0 })

const cards = [
  { to: '/laboratoire/biologiste/validation', icon: 'verified', title: 'Validation', desc: 'Valider et publier les résultats.' },
  { to: '/laboratoire/biologiste/resultats', icon: 'science', title: 'Résultats', desc: 'Consultation et historique des analyses.' },
  { to: '/laboratory', icon: 'biotech', title: 'Prescriptions', desc: 'Examens prescrits et suivi clinique.' },
  { to: '/notifications', icon: 'notifications', title: 'Notifications', desc: 'Alertes laboratoire.' },
]

onMounted(async () => {
  try {
    const [attente, examens] = await Promise.all([
      getExamensEnAttente().catch(() => []),
      getExamens().catch(() => []),
    ])
    stats.value.aValider = attente.length || 0
    stats.value.enAttente = attente.filter(e => e.statut === 'EN_COURS' || e.statut === 'PRESCRIT').length || 0
    stats.value.valides = examens.filter(e => e.statut === 'VALIDE' || e.statut === 'PUBLIE').length || 0
    const total = examens.length || 1
    stats.value.taux = Math.round((stats.value.valides / total) * 100)
  } catch (e) {
    console.error('Erreur stats biologiste:', e)
  }
})
</script>