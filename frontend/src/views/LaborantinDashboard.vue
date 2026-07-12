<template>
  <div class="p-4 sm:p-6">
    <div class="mb-6 flex flex-col gap-3 lg:flex-row lg:items-end lg:justify-between">
      <div>
        <h1 class="sghi-title-responsive dark:text-white">Tableau de bord - Laborantin</h1>
        <p class="text-sm text-gray-500 dark:text-gray-400">SGHL - Cluster Laboratoire Central · {{ instrumentStatus }}</p>
      </div>
      <button @click="load" class="rounded-lg border dark:border-gray-700 px-4 py-2 text-sm hover:bg-slate-50 dark:hover:bg-slate-800 dark:text-gray-300 transition">
        <span class="material-symbols-outlined text-sm align-middle">refresh</span>
        Actualiser
      </button>
    </div>

    <!-- KPIs Cards -->
    <div class="grid gap-6 sm:grid-cols-2 xl:grid-cols-4">
      <div v-for="card in kpiCards" :key="card.label" class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5 border-l-4" :class="card.border">
        <p class="text-sm text-gray-500 dark:text-gray-400">{{ card.label }}</p>
        <p class="mt-2 text-3xl font-semibold dark:text-white" :class="card.class">{{ card.value }}</p>
        <p class="mt-1 text-xs text-gray-400 dark:text-gray-500">{{ card.hint }}</p>
      </div>
    </div>

    <!-- Graphiques -->
    <div class="mt-8 grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- TAT Graph -->
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white mb-4">Délai de traitement (TAT) - 24h</h2>
        <div class="h-56 flex items-end gap-2 border-b border-l border-slate-200 dark:border-gray-700 px-3 pt-4">
          <div
            v-for="bar in tatBars"
            :key="bar.hour"
            class="flex-1 rounded-t transition-all duration-300"
            :class="bar.critical ? 'bg-red-500' : 'bg-indigo-500'"
            :style="{ height: `${bar.height}%` }"
            :title="`${bar.hour}h · ${bar.count} min TAT`"
          />
        </div>
        <div class="mt-2 flex justify-between text-[11px] text-gray-400 dark:text-gray-500">
          <span>-24h</span>
          <span>Maintenant</span>
        </div>
      </div>

      <!-- Urgent Validations -->
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white mb-4">Validations urgentes</h2>
        <div v-if="urgentList.length === 0" class="text-sm text-gray-500 dark:text-gray-400 text-center py-8">
          <span class="material-symbols-outlined text-4xl">check_circle</span>
          <p class="mt-2">Aucun item urgent</p>
        </div>
        <ul v-else class="space-y-2 max-h-64 overflow-y-auto">
          <li v-for="u in urgentList" :key="u.patient_id" class="flex items-center justify-between gap-3 rounded-lg border dark:border-gray-700 p-3 hover:bg-gray-50 dark:hover:bg-slate-700 transition">
            <div>
              <div class="font-medium dark:text-white">{{ u.patient_name }}</div>
              <div class="text-xs text-gray-500 dark:text-gray-400">{{ u.test_name }} · {{ u.priority }}</div>
            </div>
            <div class="text-right">
              <div class="text-sm font-semibold text-red-600 dark:text-red-400">{{ u.elapsed_time_minutes }} min</div>
              <div class="text-xs text-gray-500 dark:text-gray-400">{{ u.test_value }}</div>
            </div>
          </li>
        </ul>
      </div>
    </div>

    <!-- Recent Orders Table -->
    <div class="mt-8 bg-white dark:bg-slate-800 rounded-xl shadow-sm overflow-hidden">
      <div class="p-5 border-b dark:border-gray-700 flex justify-between items-center">
        <h2 class="font-semibold dark:text-white">Commandes laboratoire récentes</h2>
        <span class="text-xs text-gray-400 dark:text-gray-500">{{ recentOrders.length }} commandes</span>
      </div>
      <div class="overflow-x-auto">
        <table class="min-w-full text-left text-sm">
          <thead class="bg-gray-50 dark:bg-slate-900 text-gray-600 dark:text-gray-400">
            <tr>
              <th class="px-4 py-3 font-semibold">ID</th>
              <th class="px-4 py-3 font-semibold">Patient</th>
              <th class="px-4 py-3 font-semibold">Examen</th>
              <th class="px-4 py-3 font-semibold">Statut</th>
              <th class="px-4 py-3 font-semibold">Demandé par</th>
              <th class="px-4 py-3 font-semibold text-right">TAT</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="e in recentOrders" :key="e.order_id" class="border-t dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-slate-700 transition">
              <td class="px-4 py-3 dark:text-gray-300 font-mono text-xs">LAB-{{ e.order_id }}</td>
              <td class="px-4 py-3 dark:text-gray-300">{{ e.patient_name }}</td>
              <td class="px-4 py-3 dark:text-gray-300">{{ e.assay }}</td>
              <td class="px-4 py-3">
                <span class="rounded-full px-2 py-0.5 text-xs" :class="statusClass(e.status)">{{ e.status }}</span>
              </td>
              <td class="px-4 py-3 dark:text-gray-300">{{ e.requested_by }}</td>
              <td class="px-4 py-3 dark:text-gray-300 text-right">{{ e.tat_minutes }} min</td>
            </tr>
            <tr v-if="!recentOrders.length" class="border-t dark:border-gray-700">
              <td colspan="6" class="px-4 py-8 text-center text-gray-500 dark:text-gray-400">Aucune commande laboratoire.</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue'
import { getLaborantinKPIs, getUrgentValidations, getRecentLaboratoryOrders } from '../api'
import { notifyError } from '../utils/notify'

const kpis = ref(null)
const urgentList = ref([])
const recentOrders = ref([])
const instrumentStatus = ref('Instruments opérationnels')

const kpiCards = computed(() => {
  if (!kpis.value) return []
  return [
    { label: 'Total Commandes', value: kpis.value.total_orders || 0, hint: 'Tous examens', class: '', border: 'border-l-blue-500' },
    { label: 'Échantillons en attente', value: kpis.value.pending_samples || 0, hint: 'Workflow prélèvement', class: 'text-yellow-600 dark:text-yellow-400', border: 'border-l-yellow-500' },
    { label: 'Résultats à valider', value: kpis.value.results_to_validate || 0, hint: 'Saisie/validation', class: 'text-purple-600 dark:text-purple-400', border: 'border-l-purple-500' },
    { label: 'Alertes urgentes', value: kpis.value.urgent_alerts || 0, hint: 'TAT > 24h', class: 'text-red-600 dark:text-red-400', border: 'border-l-red-500' },
  ]
})

const tatBars = computed(() => {
  if (!kpis.value || !kpis.value.tat_24h_trend) return []
  const data = kpis.value.tat_24h_trend
  const max = Math.max(1, ...data.map(b => b.tat))
  return data.map(b => ({
    hour: b.hour,
    count: b.tat,
    height: Math.max(8, Math.round((b.tat / max) * 100)),
    critical: b.tat > 60,
  }))
})

const statusClass = (statut) => ({
  PRESCRIT: 'bg-amber-100 text-amber-800 dark:bg-amber-900/30 dark:text-amber-300',
  EN_COURS: 'bg-sky-100 text-sky-800 dark:bg-sky-900/30 dark:text-sky-300',
  AFFECTE: 'bg-indigo-100 text-indigo-800 dark:bg-indigo-900/30 dark:text-indigo-300',
  ANALYSE: 'bg-purple-100 text-purple-800 dark:bg-purple-900/30 dark:text-purple-300',
  VALIDE: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300',
  PUBLIE: 'bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-300',
  DEMANDE: 'bg-amber-100 text-amber-800 dark:bg-amber-900/30 dark:text-amber-300',
  TERMINE: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300',
}[statut] || 'bg-gray-100 text-gray-700 dark:bg-gray-800 dark:text-gray-300')

const load = async () => {
  try {
    const [kpisData, urgentData, ordersData] = await Promise.all([
      getLaborantinKPIs(),
      getUrgentValidations(),
      getRecentLaboratoryOrders(20),
    ])
    kpis.value = kpisData
    urgentList.value = urgentData
    recentOrders.value = ordersData
  } catch (e) {
    notifyError(e.error || 'Impossible de charger les données du dashboard')
    kpis.value = null
    urgentList.value = []
    recentOrders.value = []
  }
}

onMounted(load)
</script>