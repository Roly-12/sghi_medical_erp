<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold text-sghi-ink">Infirmerie</h2>

    <div v-if="alertes.length" class="rounded-xl border border-amber-200 bg-amber-50 p-4">
      <p class="font-semibold text-amber-800">Doses omises ({{ alertes.length }})</p>
      <ul class="mt-2 text-sm text-amber-900">
        <li v-for="(a, i) in alertes" :key="i">{{ a.patient }} — {{ a.libelle }} ({{ formatDate(a.date_prevue) }})</li>
      </ul>
    </div>

    <div class="grid gap-6 lg:grid-cols-2">
      <div class="rounded-2xl border bg-white p-6">
        <h3 class="font-semibold mb-4">Constantes vitales</h3>
        <form class="space-y-3" @submit.prevent="submitConstantes">
          <select v-model="constForm.patient_id" required class="w-full border rounded-lg px-3 py-2">
            <option value="">Patient</option>
            <option v-for="p in patients" :key="p.id" :value="p.id">{{ p.nom }} {{ p.prenom }}</option>
          </select>
          <div class="grid grid-cols-2 gap-2">
            <input v-model.number="constForm.tension_systolique" type="number" placeholder="TA sys" class="border rounded-lg px-3 py-2" />
            <input v-model.number="constForm.tension_diastolique" type="number" placeholder="TA dia" class="border rounded-lg px-3 py-2" />
            <input v-model.number="constForm.frequence_cardiaque" type="number" placeholder="FC" class="border rounded-lg px-3 py-2" />
            <input v-model.number="constForm.temperature" step="0.1" placeholder="Temp °C" class="border rounded-lg px-3 py-2" />
            <input v-model.number="constForm.spo2" type="number" placeholder="SpO2 %" class="border rounded-lg px-3 py-2" />
            <input v-model.number="constForm.poids" step="0.1" placeholder="Poids kg" class="border rounded-lg px-3 py-2" />
          </div>
          <button type="submit" class="w-full bg-sghi-teal text-white py-2 rounded-lg">Enregistrer</button>
        </form>
      </div>

      <div class="rounded-2xl border bg-white p-6">
        <h3 class="font-semibold mb-4">Plan de soin</h3>
        <form class="space-y-3" @submit.prevent="submitPlan">
          <select v-model="planForm.patient_id" required class="w-full border rounded-lg px-3 py-2" @change="onPlanPatientChange">
            <option value="">Patient</option>
            <option v-for="p in patients" :key="p.id" :value="p.id">{{ p.nom }} {{ p.prenom }}</option>
          </select>
          <select v-model="planForm.hospitalisation_id" required class="w-full border rounded-lg px-3 py-2">
            <option value="">Hospitalisation active</option>
            <option v-for="h in hospForPlan" :key="h.id" :value="h.id">Hosp. #{{ h.id }} — {{ h.statut }}</option>
          </select>
          <input v-model="planForm.libelle" placeholder="Médicament / soin" required class="w-full border rounded-lg px-3 py-2" />
          <input v-model.number="planForm.frequence_heures" type="number" min="1" placeholder="Fréquence (heures)" class="w-full border rounded-lg px-3 py-2" />
          <button type="submit" class="w-full bg-green-600 text-white py-2 rounded-lg">Créer le plan</button>
        </form>
      </div>
    </div>

    <div class="rounded-2xl border bg-white p-6">
      <h3 class="font-semibold mb-4">Graphiques & historique</h3>
      <select v-model="selectedPatient" @change="loadHistorique" class="mb-4 border rounded-lg px-3 py-2">
        <option value="">Choisir un patient</option>
        <option v-for="p in patients" :key="p.id" :value="p.id">{{ p.nom }} {{ p.prenom }}</option>
      </select>
      <div v-if="tendances.labels?.length" class="grid gap-4 md:grid-cols-2 mb-6">
        <VitalsChart title="FC (bpm)" :labels="tendances.labels" :values="tendances.fc" />
        <VitalsChart title="TA systolique" :labels="tendances.labels" :values="tendances.ta_sys" />
        <VitalsChart title="Température °C" :labels="tendances.labels" :values="tendances.temp" />
        <VitalsChart title="SpO2 %" :labels="tendances.labels" :values="tendances.spo2" />
      </div>
      <div v-for="c in historique" :key="c.id" class="text-sm border-t py-2">
        {{ formatDate(c.date) }} —
        <span v-if="c.ta">TA {{ c.ta }}</span>
        <span v-if="c.fc">, FC {{ c.fc }}</span>
        <span v-if="c.temp">, Temp {{ c.temp }}°C</span>
        <span v-if="c.spo2">, SpO2 {{ c.spo2 }}%</span>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import VitalsChart from '../components/VitalsChart.vue'
import {
  getPatients, saisirConstantes, creerPlanSoin,
  getConstantesPatient, getAlertesDosesOmises, getTendancesConstantes,
  getActiveHospitalisations, formatApiError,
} from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const patients = ref([])
const alertes = ref([])
const historique = ref([])
const tendances = ref({ labels: [], fc: [], ta_sys: [], temp: [], spo2: [] })
const selectedPatient = ref('')
const hospitalisations = ref([])
const hospForPlan = ref([])
const constForm = ref({
  patient_id: '', tension_systolique: null, tension_diastolique: null,
  frequence_cardiaque: null, temperature: null, spo2: null, poids: null,
})
const planForm = ref({ patient_id: '', hospitalisation_id: '', libelle: '', frequence_heures: 8 })

const formatDate = (d) => (d ? new Date(d).toLocaleString('fr-FR') : '—')

const onPlanPatientChange = () => {
  const pid = Number(planForm.value.patient_id)
  hospForPlan.value = hospitalisations.value.filter(
    (h) => h.patient_id === pid && h.statut === 'ACTIVE'
  )
  planForm.value.hospitalisation_id = hospForPlan.value[0]?.id || ''
}

const loadHistorique = async () => {
  if (!selectedPatient.value) {
    historique.value = []
    tendances.value = { labels: [], fc: [], ta_sys: [], temp: [], spo2: [] }
    return
  }
  const id = Number(selectedPatient.value)
  historique.value = await getConstantesPatient(id)
  tendances.value = await getTendancesConstantes(id)
}

const submitConstantes = async () => {
  try {
    const payload = {
      patient_id: Number(constForm.value.patient_id),
      tension_systolique: constForm.value.tension_systolique || null,
      tension_diastolique: constForm.value.tension_diastolique || null,
      frequence_cardiaque: constForm.value.frequence_cardiaque || null,
      temperature: constForm.value.temperature || null,
      spo2: constForm.value.spo2 || null,
      poids: constForm.value.poids || null,
    }
    await saisirConstantes(payload)
    notifySuccess('Constantes enregistrées')
    if (selectedPatient.value === String(constForm.value.patient_id)) await loadHistorique()
  } catch (e) {
    notifyError(formatApiError(e, 'Erreur constantes'))
  }
}

const submitPlan = async () => {
  try {
    await creerPlanSoin({
      patient_id: Number(planForm.value.patient_id),
      hospitalisation_id: Number(planForm.value.hospitalisation_id),
      libelle: planForm.value.libelle,
      frequence_heures: planForm.value.frequence_heures || 8,
    })
    notifySuccess('Plan de soin créé')
    alertes.value = await getAlertesDosesOmises()
  } catch (e) {
    notifyError(formatApiError(e, 'Erreur plan de soin'))
  }
}

onMounted(async () => {
  patients.value = await getPatients()
  try { hospitalisations.value = await getActiveHospitalisations() } catch { hospitalisations.value = [] }
  try { alertes.value = await getAlertesDosesOmises() } catch { alertes.value = [] }
})
</script>
