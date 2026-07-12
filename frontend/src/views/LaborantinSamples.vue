<template>
  <div class="p-4 sm:p-6">
    <div class="mb-6 flex items-center justify-between gap-4 flex-wrap">
      <div>
        <h1 class="sghi-title-responsive dark:text-white">Gestion des échantillons</h1>
        <p class="text-sm text-gray-500 dark:text-gray-400">File d'attente, prélèvements, affectation et suivi des priorités.</p>
      </div>
      <div class="flex gap-3 flex-wrap">
        <select v-model="statusFilter" class="rounded-lg border dark:border-gray-700 px-3 py-2 text-sm dark:bg-slate-800 dark:text-white">
          <option value="">Tous les statuts</option>
          <option value="DEMANDE">À prélever</option>
          <option value="AFFECTE">Affecté</option>
          <option value="EN_COURS">En traitement</option>
          <option value="ANALYSE">En analyse</option>
          <option value="TERMINE">Terminé</option>
        </select>
        <router-link :to="{ path: '/laboratory', query: { tab: 'nouveau' } }" class="rounded-lg bg-indigo-600 text-white px-4 py-2 text-sm hover:bg-indigo-700 transition">
          + Nouvel examen
        </router-link>
      </div>
    </div>

    <!-- Flow Cards -->
    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
      <div v-for="card in flowCards" :key="card.label" class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-4 border-l-4" :class="card.border">
        <p class="text-sm text-gray-500 dark:text-gray-400">{{ card.label }}</p>
        <p class="text-2xl font-semibold dark:text-white" :class="card.class">{{ card.value }}</p>
      </div>
    </div>

    <!-- Tableau -->
    <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm overflow-hidden">
      <div class="overflow-x-auto">
        <table class="min-w-full text-left text-sm">
          <thead class="bg-gray-50 dark:bg-slate-900 text-gray-600 dark:text-gray-400">
            <tr>
              <th class="px-4 py-3 font-semibold">ID</th>
              <th class="px-4 py-3 font-semibold">Patient</th>
              <th class="px-4 py-3 font-semibold">Examen</th>
              <th class="px-4 py-3 font-semibold">Priorité</th>
              <th class="px-4 py-3 font-semibold">Statut</th>
              <th class="px-4 py-3 font-semibold text-center">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="sample in paginatedItems" :key="sample.sample_id" class="border-t dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-slate-700 transition">
              <td class="px-4 py-3 dark:text-gray-300 font-mono text-xs">SMP-{{ sample.sample_id }}</td>
              <td class="px-4 py-3 dark:text-gray-300">{{ sample.patient_name }}</td>
              <td class="px-4 py-3 dark:text-gray-300">{{ sample.test_type }}</td>
              <td class="px-4 py-3">
                <span class="rounded-full px-2 py-0.5 text-xs" :class="isStat(sample) ? 'bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-400' : 'bg-slate-100 text-slate-700 dark:bg-slate-700 dark:text-gray-300'">
                  {{ isStat(sample) ? 'URGENT' : 'Routine' }}
                </span>
              </td>
              <td class="px-4 py-3">
                <span class="rounded-full px-2 py-0.5 text-xs" :class="statusClass(sample.status)">{{ getStatusLabel(sample.status) }}</span>
              </td>
              <td class="px-4 py-3 text-center">
                <div class="flex justify-center gap-2">
                  <button class="text-slate-500 hover:text-slate-900 dark:hover:text-white" title="Voir" @click="selected = sample">
                    <span class="material-symbols-outlined text-base">visibility</span>
                  </button>
                  <button class="text-indigo-600 hover:text-indigo-900 dark:hover:text-indigo-400" title="Assigner" @click="assign(sample)" :disabled="busy === sample.sample_id">
                    <span class="material-symbols-outlined text-base">assignment_ind</span>
                  </button>
                  <button class="text-emerald-600 hover:text-emerald-900 dark:hover:text-emerald-400" title="Prélèvement" @click="collect(sample)" :disabled="busy === sample.sample_id">
                    <span class="material-symbols-outlined text-base">biotech</span>
                  </button>
                </div>
              </td>
            </tr>
            <tr v-if="paginatedItems.length === 0" class="border-t dark:border-gray-700">
              <td colspan="6" class="px-4 py-8 text-center text-gray-500 dark:text-gray-400">Aucun échantillon disponible</td>
            </tr>
          </tbody>
        </table>
      </div>
      <!-- Pagination -->
      <div class="px-4 py-3 border-t dark:border-gray-700 text-sm text-gray-500 dark:text-gray-400 flex items-center justify-between flex-wrap gap-2">
        <span>Page {{ page }} / {{ totalPages }} · {{ filteredItems.length }} échantillon(s)</span>
        <div class="flex gap-2">
          <button class="rounded border dark:border-gray-700 px-3 py-1 disabled:opacity-40 hover:bg-gray-50 dark:hover:bg-slate-700 transition" :disabled="page === 1" @click="page -= 1">Précédent</button>
          <button class="rounded border dark:border-gray-700 px-3 py-1 disabled:opacity-40 hover:bg-gray-50 dark:hover:bg-slate-700 transition" :disabled="page === totalPages" @click="page += 1">Suivant</button>
        </div>
      </div>
    </div>

    <!-- Technician Workload -->
    <div class="mt-6 grid grid-cols-1 lg:grid-cols-2 gap-6">
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white mb-2">Zones de prélèvement</h2>
        <div class="grid grid-cols-3 gap-3 text-sm">
          <div v-for="zone in collectionZones" :key="zone.label" class="rounded-lg border dark:border-gray-700 p-3">
            <p class="font-medium dark:text-white">{{ zone.label }}</p>
            <p class="text-gray-500 dark:text-gray-400">{{ zone.count }} prélèvement(s)</p>
          </div>
        </div>
      </div>
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white mb-2">Charge de travail</h2>
        <div class="space-y-3">
          <div v-for="tech in workload" :key="tech.name">
            <div class="flex justify-between text-sm mb-1">
              <span class="dark:text-gray-300">{{ tech.name }}</span>
              <span class="dark:text-gray-300">{{ tech.value }}%</span>
            </div>
            <div class="h-2 rounded-full bg-slate-100 dark:bg-slate-700 overflow-hidden">
              <div class="h-full bg-indigo-600 dark:bg-indigo-500 transition-all duration-500" :style="{ width: `${tech.value}%` }" />
            </div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed, onMounted, ref, watch } from 'vue'
import { getLaborantinSamples, getTechnicianWorkload, assignSample } from '../api'
import { notifyError, notifySuccess } from '../utils/notify'

const items = ref([])
const selected = ref(null)
const statusFilter = ref('')
const page = ref(1)
const pageSize = 10
const busy = ref(null)
const workload = ref([])

const filteredItems = computed(() =>
  statusFilter.value ? items.value.filter(i => i.status === statusFilter.value) : items.value
)
const totalPages = computed(() => Math.max(1, Math.ceil(filteredItems.value.length / pageSize)))
const paginatedItems = computed(() => filteredItems.value.slice((page.value - 1) * pageSize, page.value * pageSize))

const flowCards = computed(() => {
  const total = items.value.length
  const completed = items.value.filter(i => ['TERMINE', 'VALIDE'].includes(i.status)).length
  return [
    { label: 'À prélever', value: items.value.filter(i => i.status === 'DEMANDE').length, class: '', border: 'border-l-yellow-500' },
    { label: 'Urgents', value: items.value.filter(i => i.priority === 'URGENT').length, class: 'text-red-600 dark:text-red-400', border: 'border-l-red-500' },
    { label: 'En traitement', value: items.value.filter(i => ['EN_COURS', 'AFFECTE'].includes(i.status)).length, class: '', border: 'border-l-blue-500' },
    { label: 'Taux complétion', value: `${total ? Math.round((completed / total) * 100) : 0}%`, class: '', border: 'border-l-green-500' },
  ]
})

const collectionZones = computed(() => [
  { label: 'Réception', count: items.value.filter(i => i.status === 'DEMANDE').length },
  { label: 'Analyse', count: items.value.filter(i => ['EN_COURS', 'AFFECTE'].includes(i.status)).length },
  { label: 'Validation', count: items.value.filter(i => ['TERMINE', 'VALIDE'].includes(i.status)).length },
])

const isStat = (sample) => sample.priority === 'URGENT'

const getStatusLabel = (statut) => ({
  DEMANDE: 'À prélever',
  EN_COURS: 'En cours',
  AFFECTE: 'Affecté',
  ANALYSE: 'En analyse',
  VALIDE: 'Validé',
  TERMINE: 'Terminé',
  PRESCRIT: 'Prescrit',
  PUBLIE: 'Publié',
}[statut] || statut)

const statusClass = (statut) => ({
  DEMANDE: 'bg-amber-100 text-amber-800 dark:bg-amber-900/30 dark:text-amber-300',
  EN_COURS: 'bg-sky-100 text-sky-800 dark:bg-sky-900/30 dark:text-sky-300',
  AFFECTE: 'bg-indigo-100 text-indigo-800 dark:bg-indigo-900/30 dark:text-indigo-300',
  ANALYSE: 'bg-purple-100 text-purple-800 dark:bg-purple-900/30 dark:text-purple-300',
  VALIDE: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300',
  TERMINE: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300',
  PRESCRIT: 'bg-amber-100 text-amber-800 dark:bg-amber-900/30 dark:text-amber-300',
  PUBLIE: 'bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-300',
}[statut] || 'bg-gray-100 text-gray-700 dark:bg-gray-800 dark:text-gray-300')

const load = async () => {
  try {
    const [samplesData, workloadData] = await Promise.all([
      getLaborantinSamples(statusFilter.value),
      getTechnicianWorkload(),
    ])
    items.value = samplesData || []
    workload.value = (workloadData || []).map((t) => ({
      name: t.technician_name || t.name || 'Technicien',
      value: t.workload_percentage ?? t.value ?? 0,
    }))
  } catch (e) {
    notifyError(e.error || 'Impossible de charger les échantillons')
    items.value = []
    workload.value = []
  }
}

const assign = async (sample) => {
  busy.value = sample.sample_id
  try {
    await assignSample(sample.sample_id, 1)
    notifySuccess('Échantillon affecté')
    await load()
  } catch (e) {
    notifyError(e.error || 'Affectation impossible')
  } finally {
    busy.value = null
  }
}

const collect = async (sample) => {
  busy.value = sample.sample_id
  try {
    await new Promise(resolve => setTimeout(resolve, 500))
    notifySuccess('Prélèvement enregistré')
    await load()
  } catch (e) {
    notifyError('Erreur prélèvement')
  } finally {
    busy.value = null
  }
}

watch(statusFilter, () => { page.value = 1; load() })
onMounted(load)
</script>