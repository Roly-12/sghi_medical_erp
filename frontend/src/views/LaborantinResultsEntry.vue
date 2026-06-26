<template>
  <div class="p-6">
    <div class="mb-6 flex items-start justify-between gap-4 flex-wrap">
      <div>
        <h1 class="text-2xl font-bold dark:text-white">Saisie des résultats</h1>
        <p class="text-sm text-gray-500 dark:text-gray-400">Entrée des résultats avec traçabilité et contrôle qualité.</p>
      </div>
      <div class="text-right">
        <div class="text-sm text-gray-500 dark:text-gray-400">Statut QC</div>
        <div class="font-semibold text-green-600 dark:text-green-400">{{ qcStatus }}</div>
      </div>
    </div>

    <div class="grid grid-cols-1 xl:grid-cols-3 gap-6">
      <!-- Panneau gauche - Détails patient -->
      <div class="xl:col-span-1 bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white mb-3">Détails patient</h2>
        <div v-if="selectedExam" class="space-y-2 text-sm">
          <div><span class="text-gray-500 dark:text-gray-400">Patient:</span> <span class="font-medium dark:text-white">{{ selectedExam.patient_name }}</span></div>
          <div><span class="text-gray-500 dark:text-gray-400">Numéro accession:</span> <span class="dark:text-gray-300">{{ selectedExam.accession_number }}</span></div>
          <div><span class="text-gray-500 dark:text-gray-400">Spécimen:</span> <span class="dark:text-gray-300">{{ selectedExam.collection_date }}</span></div>
          <div><span class="text-gray-500 dark:text-gray-400">Examen:</span> <span class="dark:text-gray-300">{{ selectedExam.test_type }}</span></div>
          <div class="mt-4 pt-4 border-t dark:border-gray-700">
            <span class="text-gray-500 dark:text-gray-400">Statut:</span>
            <span class="ml-2 rounded-full px-2 py-0.5 text-xs" :class="statusClass(selectedExam.status)">{{ selectedExam.status }}</span>
          </div>
        </div>
        <div v-else class="text-sm text-gray-500 dark:text-gray-400 text-center py-8">
          <span class="material-symbols-outlined text-4xl">person_search</span>
          <p class="mt-2">Sélectionnez un examen</p>
        </div>

        <div class="mt-5">
          <label class="block text-sm font-medium dark:text-gray-300 mb-1">Examen en cours</label>
          <select v-model="selectedExamId" class="w-full border dark:border-gray-700 rounded-lg px-3 py-2 dark:bg-slate-700 dark:text-white" @change="loadExam">
            <option value="">— Sélectionner —</option>
            <option v-for="e in examensEnCours" :key="e.sample_id" :value="e.sample_id">{{ e.patient_name }} - {{ e.test_type }}</option>
          </select>
        </div>
      </div>

      <!-- Panneau central - Audit Trail -->
      <div class="xl:col-span-1 bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white mb-3">Audit Trail</h2>
        <div v-if="selectedExam" class="text-sm">
          <div class="rounded-lg border dark:border-gray-700 p-3 bg-gray-50 dark:bg-slate-700/50 mb-3">
            <p class="font-medium dark:text-white">Historique des actions</p>
          </div>
          <ul class="space-y-2 max-h-64 overflow-y-auto">
            <li v-for="(log, index) in auditLogs" :key="index" class="flex items-start gap-2 text-xs text-gray-500 dark:text-gray-400 border-b dark:border-gray-700 pb-2">
              <span class="material-symbols-outlined text-sm">{{ log.icon }}</span>
              <div>
                <p>{{ log.message }}</p>
                <p class="text-[10px]">{{ log.date }}</p>
              </div>
            </li>
            <li v-if="!auditLogs.length" class="text-center py-4 text-gray-400 dark:text-gray-500">
              Aucune action enregistrée
            </li>
          </ul>
        </div>
        <div v-else class="text-sm text-gray-500 dark:text-gray-400 text-center py-8">
          <span class="material-symbols-outlined text-4xl">history</span>
          <p class="mt-2">Sélectionnez un examen</p>
        </div>
      </div>

      <!-- Panneau droit - Saisie résultats -->
      <div class="xl:col-span-1 bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white mb-3">Saisie des résultats</h2>
        <div v-if="selectedExam" class="space-y-4">
          <div class="rounded-lg border dark:border-gray-700 p-3 bg-gray-50 dark:bg-slate-700/50">
            <div class="grid grid-cols-2 gap-2">
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">Paramètre</div>
                <input v-model="row.parameter" class="w-full border dark:border-gray-600 rounded-lg px-2 py-1 text-sm dark:bg-slate-700 dark:text-white" placeholder="Ex: Glycémie" />
              </div>
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">Valeur</div>
                <input v-model="row.value" type="text" class="w-full border dark:border-gray-600 rounded-lg px-2 py-1 text-sm dark:bg-slate-700 dark:text-white" placeholder="Ex: 1.2" />
              </div>
            </div>
            <div class="mt-2 grid grid-cols-2 gap-2">
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">Unité</div>
                <input v-model="row.unit" class="w-full border dark:border-gray-600 rounded-lg px-2 py-1 text-sm dark:bg-slate-700 dark:text-white" placeholder="Ex: g/L" />
              </div>
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">Flag</div>
                <select v-model="row.flag" class="w-full border dark:border-gray-600 rounded-lg px-2 py-1 text-sm dark:bg-slate-700 dark:text-white">
                  <option value="Normal">Normal</option>
                  <option value="High">Élevé</option>
                  <option value="Low">Bas</option>
                </select>
              </div>
            </div>
          </div>

          <button class="w-full rounded-lg bg-green-600 text-white py-2 text-sm hover:bg-green-700 transition" type="button" @click="saveLabResult">
            <span class="material-symbols-outlined text-sm align-middle">save</span>
            Enregistrer le résultat
          </button>

          <button class="w-full rounded-lg border dark:border-gray-600 py-2 text-sm dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-slate-700 transition" type="button" disabled>
            <span class="material-symbols-outlined text-sm align-middle">verified</span>
            Valider (Réservé Biologiste)
          </button>

          <div class="text-xs text-gray-500 dark:text-gray-400 text-center">
            ⏰ Validation deadline: {{ validationDeadline || '—' }}
          </div>
        </div>
        <div v-else class="text-sm text-gray-500 dark:text-gray-400 text-center py-8">
          <span class="material-symbols-outlined text-4xl">science</span>
          <p class="mt-2">Sélectionnez un examen</p>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getLaborantinSamples, validateSampleResult } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const examensEnCours = ref([])
const selectedExamId = ref('')
const selectedExam = ref(null)
const qcStatus = ref('Passed')
const validationDeadline = ref('')
const auditLogs = ref([])

const row = ref({ parameter: '', value: '', unit: '', flag: 'Normal' })

const statusClass = (statut) => ({
  DEMANDE: 'bg-amber-100 text-amber-800 dark:bg-amber-900/30 dark:text-amber-300',
  EN_COURS: 'bg-sky-100 text-sky-800 dark:bg-sky-900/30 dark:text-sky-300',
  AFFECTE: 'bg-indigo-100 text-indigo-800 dark:bg-indigo-900/30 dark:text-indigo-300',
  ANALYSE: 'bg-purple-100 text-purple-800 dark:bg-purple-900/30 dark:text-purple-300',
  VALIDE: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300',
  TERMINE: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300',
}[statut] || 'bg-gray-100 text-gray-700 dark:bg-gray-800 dark:text-gray-300')

const load = async () => {
  try {
    const samples = await getLaborantinSamples('EN_COURS')
    examensEnCours.value = samples || []
  } catch (e) {
    examensEnCours.value = []
  }
}

const loadExam = () => {
  if (!selectedExamId.value) {
    selectedExam.value = null
    auditLogs.value = []
    return
  }
  const id = parseInt(selectedExamId.value)
  selectedExam.value = examensEnCours.value.find(e => e.sample_id === id) || null
  
  // Simuler des logs d'audit
  if (selectedExam.value) {
    auditLogs.value = [
      { icon: 'event', message: 'Examen créé', date: new Date().toLocaleString() },
      { icon: 'person', message: 'Prélèvement effectué par laborantin', date: new Date().toLocaleString() },
      { icon: 'science', message: 'Analyse en cours', date: new Date().toLocaleString() },
    ]
    validationDeadline.value = new Date(Date.now() + 2 * 24 * 60 * 60 * 1000).toLocaleString()
  }
}

const saveLabResult = async () => {
  if (!selectedExam.value) {
    notifyError('Aucun examen sélectionné')
    return
  }
  
  if (!row.value.parameter || !row.value.value) {
    notifyError('Veuillez remplir le paramètre et la valeur')
    return
  }
  
  const payload = {
    resultat: `${row.value.parameter}: ${row.value.value} ${row.value.unit || ''} (${row.value.flag})`,
  }
  
  try {
    await validateSampleResult(selectedExam.value.sample_id, payload)
    notifySuccess('Résultat enregistré avec succès')
    // Ajouter l'audit
    auditLogs.value.unshift({
      icon: 'edit',
      message: `Résultat saisi: ${payload.resultat}`,
      date: new Date().toLocaleString()
    })
    row.value = { parameter: '', value: '', unit: '', flag: 'Normal' }
    await load()
  } catch (e) {
    notifyError('Erreur lors de l\'enregistrement du résultat')
  }
}

onMounted(load)
</script>