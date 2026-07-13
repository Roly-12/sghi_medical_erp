<template>
  <section class="space-y-6">
    <!-- Stats Cards -->
    <div class="grid gap-6 sm:grid-cols-2 xl:grid-cols-4">
      <div class="glass-card p-6 rounded-3xl shadow-sm hover:shadow-lg transition">
        <p class="text-sm text-slate-500 dark:text-gray-400">Patients totaux</p>
        <h2 class="mt-4 text-3xl font-semibold text-slate-900 dark:text-white">{{ stats.patients }}</h2>
      </div>
      <div class="glass-card p-6 rounded-3xl shadow-sm hover:shadow-lg transition">
        <p class="text-sm text-slate-500 dark:text-gray-400">Lits occupés</p>
        <h2 class="mt-4 text-3xl font-semibold text-slate-900 dark:text-white">{{ stats.bedsOccupied }}/{{ stats.totalBeds }}</h2>
        <div class="mt-2 h-2 bg-gray-200 dark:bg-gray-700 rounded-full">
          <div class="h-2 bg-indigo-600 rounded-full" :style="{ width: occupancyRate + '%' }"></div>
        </div>
      </div>
      <div class="glass-card p-6 rounded-3xl shadow-sm hover:shadow-lg transition">
        <p class="text-sm text-slate-500 dark:text-gray-400">Hospitalisations actives</p>
        <h2 class="mt-4 text-3xl font-semibold text-slate-900 dark:text-white">{{ stats.hospitalisations }}</h2>
      </div>
      <div class="glass-card p-6 rounded-3xl shadow-sm hover:shadow-lg transition">
        <p class="text-sm text-slate-500 dark:text-gray-400">Produits critiques</p>
        <h2 class="mt-4 text-3xl font-semibold text-red-600">{{ stats.criticalProducts }}</h2>
      </div>
    </div>

    <!-- Statistiques par rôle - UNIQUEMENT ADMIN/SUPER_ADMIN -->
    <div v-if="isAdmin" class="glass-card p-6 rounded-3xl shadow-sm">
      <div class="flex items-center gap-3 mb-4">
        <span class="material-symbols-outlined text-indigo-600">analytics</span>
        <h3 class="text-lg font-semibold text-slate-900 dark:text-white">📊 Statistiques par rôle</h3>
        <button @click="refreshStats" class="ml-auto text-sm text-indigo-600 hover:underline">
          Actualiser
        </button>
      </div>
      <div v-if="loadingStats" class="text-center py-4">
        <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-indigo-600 mx-auto"></div>
        <p class="text-sm text-slate-500 dark:text-gray-400 mt-2">Chargement des statistiques...</p>
      </div>
      <div v-else class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-slate-50 dark:bg-slate-800">
            <tr>
              <th class="px-4 py-2 text-left text-slate-700 dark:text-gray-300">Rôle</th>
              <th class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">👤 Utilisateurs</th>
              <th class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">📋 Consultations</th>
              <th class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">📅 RDV</th>
              <th class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">💊 Prescriptions</th>
              <th class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">🔬 Examens</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(data, role) in statsParRole" :key="role" v-show="data" class="border-t dark:border-gray-700 hover:bg-slate-50 dark:hover:bg-slate-800">
              <td class="px-4 py-2 font-semibold text-slate-900 dark:text-white">{{ role }}</td>
              <td class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">{{ data?.total_utilisateurs ?? 0 }}</td>
              <td class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">{{ data?.nb_consultations_total ?? 0 }}</td>
              <td class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">{{ data?.nb_rdv_total ?? 0 }}</td>
              <td class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">{{ data?.nb_prescriptions_total ?? 0 }}</td>
              <td class="px-4 py-2 text-center text-slate-700 dark:text-gray-300">{{ data?.nb_examens_total ?? 0 }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Graphiques avancés - UNIQUEMENT ADMIN/SUPER_ADMIN -->
    <StatsCharts v-if="isAdmin" />

    <div class="grid gap-6 lg:grid-cols-2">
      <!-- Derniers patients -->
      <div class="glass-card p-6 rounded-3xl shadow-sm hover:shadow-lg transition">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-semibold text-slate-900 dark:text-white">Derniers patients</h3>
          <router-link to="/patients" class="text-sm text-indigo-600 hover:underline">Voir tout</router-link>
        </div>
        <div class="mt-6 space-y-4">
          <div v-for="patient in recentPatients" :key="patient.id" class="rounded-xl border border-slate-200 dark:border-gray-700 p-4">
            <p class="font-medium text-slate-900 dark:text-white">{{ patient.nom }} {{ patient.prenom }}</p>
            <p class="text-sm text-slate-500 dark:text-gray-400">{{ patient.telephone || patient.email || '—' }}</p>
          </div>
          <div v-if="recentPatients.length === 0" class="text-sm text-slate-500 dark:text-gray-400 text-center py-4">
            Aucun patient récent
          </div>
        </div>
      </div>

      <!-- Alertes système -->
      <div class="glass-card p-6 rounded-3xl shadow-sm hover:shadow-lg transition">
        <h3 class="text-lg font-semibold text-slate-900 dark:text-white">Alertes système</h3>
        <div class="mt-6 space-y-4">
          <div v-for="alert in alerts" :key="alert.title" class="rounded-xl border border-slate-200 dark:border-gray-700 p-4" :class="alert.type === 'error' ? 'bg-red-50 dark:bg-red-900/20' : 'bg-orange-50 dark:bg-orange-900/20'">
            <p class="text-sm font-semibold" :class="alert.type === 'error' ? 'text-red-700 dark:text-red-400' : 'text-orange-700 dark:text-orange-400'">
              {{ alert.title }}
            </p>
            <p class="text-sm text-slate-600 dark:text-gray-400">{{ alert.message }}</p>
          </div>
          <div v-if="alerts.length === 0" class="text-sm text-slate-500 dark:text-gray-400 text-center py-4">
            Aucune alerte pour le moment
          </div>
        </div>
      </div>
    </div>
  </section>
</template>

<script>
import { ref, computed, onMounted } from 'vue'
import { getPatients, getDashboardStats, getStatistiquesRole } from '../api'
import StatsCharts from '../components/StatsCharts.vue'
import { notifySuccess } from '../utils/notify'
import { getUserRole } from '../utils/auth'

export default {
  name: 'Dashboard',
  components: { StatsCharts },
  setup() {
    const userRole = getUserRole()
    const isAdmin = computed(() => ['ADMIN', 'SUPER_ADMIN'].includes(userRole))
    
    const stats = ref({ patients: 0, bedsOccupied: 0, totalBeds: 0, hospitalisations: 0, criticalProducts: 0 })
    const recentPatients = ref([])
    const alerts = ref([])
    const statsParRole = ref({})
    const loadingStats = ref(true)

    const occupancyRate = computed(() => stats.value.taux_occupation || 0)

    const fetchData = async () => {
      try {
        const [dash, patients] = await Promise.all([
          getDashboardStats(),
          getPatients(1, 10),
        ])
        stats.value = {
          patients: dash.total_patients ?? 0,
          bedsOccupied: dash.lits_occupes ?? 0,
          totalBeds: dash.total_lits ?? 0,
          hospitalisations: dash.hospitalisations_actives ?? 0,
          criticalProducts: dash.produits_critiques ?? 0,
          taux_occupation: dash.taux_occupation ?? 0,
        }
        recentPatients.value = (patients || []).slice(-5).reverse()
        alerts.value = []
        if (occupancyRate.value > 90) {
          alerts.value.push({
            title: 'Taux d\'occupation critique',
            message: `${occupancyRate.value}% des lits sont occupés.`,
            type: 'error',
          })
        }
        if (stats.value.criticalProducts > 0) {
          alerts.value.push({
            title: 'Stock pharmacie critique',
            message: `${stats.value.criticalProducts} produit(s) sous le seuil.`,
            type: 'warning',
          })
        }
        
        await loadStats()
      } catch (error) {
        console.error('Erreur chargement dashboard:', error)
        loadingStats.value = false
      }
    }

    const loadStats = async () => {
      loadingStats.value = true
      const roles = ['MEDECIN', 'PHARMACIEN', 'SECRETAIRE', 'INFIRMIER', 'LABORANTIN']
      for (const role of roles) {
        try {
          const data = await getStatistiquesRole(role)
          statsParRole.value[role] = data
        } catch {
          statsParRole.value[role] = { total_utilisateurs: 0, nb_consultations_total: 0, nb_rdv_total: 0, nb_prescriptions_total: 0 }
        }
      }
      loadingStats.value = false
    }

    const refreshStats = async () => {
      await loadStats()
      notifySuccess('Statistiques actualisées')
    }

    onMounted(fetchData)

    return { stats, recentPatients, alerts, occupancyRate, statsParRole, loadingStats, refreshStats, isAdmin, userRole }
  }
}
</script>

<style scoped>
.glass-card {
  background: rgba(255, 255, 255, 0.9);
  backdrop-filter: blur(10px);
  border: 1px solid rgba(255, 255, 255, 0.2);
}

.dark .glass-card {
  background: rgba(26, 42, 37, 0.95);
  border-color: rgba(42, 63, 56, 0.5);
}
</style>