<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Espace infirmier(ère)</h1>
      <p class="sghi-page-subtitle">Soins, constantes vitales et logistique des lits.</p>
    </div>

    <!-- Stats Infirmier -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted">Patients sous soins</p>
        <p class="text-2xl font-bold text-sghi-ink">{{ stats.patients }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-yellow-500">
        <p class="text-xs text-sghi-muted">Alertes doses omises</p>
        <p class="text-2xl font-bold text-yellow-600">{{ stats.alertes }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-blue-500">
        <p class="text-xs text-sghi-muted">Constantes saisies</p>
        <p class="text-2xl font-bold text-blue-600">{{ stats.constantes }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-green-500">
        <p class="text-xs text-sghi-muted">Plans de soins</p>
        <p class="text-2xl font-bold text-green-600">{{ stats.plans }}</p>
      </div>
    </div>

    <!-- Graphiques Infirmier -->
    <RoleStatsCharts role="INFIRMIER" :stats="stats" />

    <!-- Cartes -->
    <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
      <router-link
        v-for="card in cards"
        :key="card.to"
        :to="card.to"
        class="sghi-card sghi-card-hover p-4 sm:p-6 group block"
      >
        <div class="w-11 h-11 rounded-xl bg-rose-50 text-rose-700 flex items-center justify-center mb-4">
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
import { getActiveHospitalisations, getAlertesDosesOmises, formatApiError } from '../api'
import { notifyError } from '../utils/notify'
import RoleStatsCharts from '../components/RoleStatsCharts.vue'

const stats = ref({ patients: 0, alertes: 0, constantes: 0, plans: 0 })

const cards = [
  { to: '/infirmerie', icon: 'monitor_heart', title: 'Infirmerie', desc: 'Constantes, graphiques, plans de soins.' },
  { to: '/patients', icon: 'groups', title: 'Patients', desc: 'Dossiers et identifiants.' },
  { to: '/beds', icon: 'bed', title: 'Lits', desc: 'Occupation et disponibilités.' },
  { to: '/hospitalisations', icon: 'local_hospital', title: 'Hospitalisations', desc: 'Suivi des séjours.' },
  { to: '/consultations', icon: 'medical_information', title: 'Consultations', desc: 'Lecture des passages.' },
]

onMounted(async () => {
  try {
    const [hosp, alertes] = await Promise.all([
      getActiveHospitalisations(),
      getAlertesDosesOmises(),
    ])
    stats.value.patients = hosp.length || 0
    stats.value.alertes = alertes.length || 0
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible de charger les statistiques infirmier.'))
  }
})
</script>