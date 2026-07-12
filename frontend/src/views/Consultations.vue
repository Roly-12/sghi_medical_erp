<template>
  <div class="space-y-6">
    <div class="sghi-page-header">
      <div>
        <h2 class="sghi-title-responsive">Consultations</h2>
        <p class="text-sm text-slate-500">Dossier clinique et codification CIM-10</p>
      </div>
      <button @click="showForm = !showForm" class="rounded-xl bg-indigo-600 px-4 py-2 text-white text-sm whitespace-nowrap">
        {{ showForm ? 'Fermer' : '+ Nouvelle consultation' }}
      </button>
    </div>

    <div v-if="showForm" class="rounded-2xl border bg-white p-4 sm:p-6 space-y-4">
      <form class="sghi-form-grid" @submit.prevent="submit">
        <select v-model="form.patient_id" required class="sghi-input">
          <option value="">Patient</option>
          <option v-for="p in patients" :key="p.id" :value="p.id">{{ p.nom }} {{ p.prenom }}</option>
        </select>
        <select v-model="form.medecin_id" required class="sghi-input">
          <option value="">Médecin</option>
          <option v-for="m in medecins" :key="m.id" :value="m.id">Dr {{ m.nom }}</option>
        </select>
        <input v-model="cimQuery" @input="searchCim" placeholder="Recherche CIM-10..." class="sghi-input col-span-1 md:col-span-2" />
        <select v-if="cimResults.length" v-model="form.cim10_id" class="md:col-span-2 border rounded-lg px-3 py-2">
          <option value="">Diagnostic CIM-10</option>
          <option v-for="c in cimResults" :key="c.id" :value="c.id">{{ c.code }} — {{ c.libelle }}</option>
        </select>
        <textarea v-model="form.motif" placeholder="Motif" class="sghi-input col-span-1 md:col-span-2" rows="2" required />
        <textarea v-model="form.notes" placeholder="Notes cliniques" class="sghi-input col-span-1 md:col-span-2" rows="3" />
        <button type="submit" class="col-span-1 md:col-span-2 bg-green-600 text-white py-2 rounded-xl">Enregistrer</button>
      </form>
    </div>

    <div class="overflow-hidden rounded-2xl border bg-white">
      <div class="sghi-table-wrap">
        <table class="min-w-full text-sm">
        <thead class="bg-slate-50">
          <tr>
            <th class="p-3 sm:p-4 text-left">Patient</th>
            <th class="p-3 sm:p-4 text-left sghi-col-hide-sm">Médecin</th>
            <th class="p-3 sm:p-4 text-left sghi-col-hide-md">CIM-10</th>
            <th class="p-3 sm:p-4 text-left">Statut</th>
            <th class="p-3 sm:p-4 text-left">Actions</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="c in consultations" :key="c.id" class="border-t">
            <td class="p-4">{{ c.patient }}</td>
            <td class="p-4">{{ c.medecin }}</td>
            <td class="p-4">{{ c.cim10_code || '—' }}</td>
            <td class="p-4">{{ c.statut }}</td>
            <td class="p-3 sm:p-4">
              <button v-if="c.statut !== 'CLOTUREE'" @click="cloturer(c.id)" class="text-indigo-600">Clôturer</button>
            </td>
          </tr>
        </tbody>
      </table>
      </div>
      <div v-if="totalPages > 1" class="sghi-pagination">
        <span>{{ totalItems }} consultation(s) — page {{ page }} / {{ totalPages }}</span>
        <div class="flex gap-2">
          <button type="button" :disabled="page <= 1" @click="goToPage(page - 1)" class="sghi-pagination-btn">← Préc.</button>
          <button type="button" :disabled="page >= totalPages" @click="goToPage(page + 1)" class="sghi-pagination-btn">Suiv. →</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import {
  getConsultations, createConsultation, cloturerConsultation,
  searchCIM10, getPatients, getDoctors,
} from '../api'

const consultations = ref([])
const patients = ref([])
const medecins = ref([])
const cimResults = ref([])
const cimQuery = ref('')
const showForm = ref(false)
const form = ref({ patient_id: '', medecin_id: '', cim10_id: '', motif: '', notes: '' })
const page = ref(1)
const totalPages = ref(1)
const totalItems = ref(0)

let cimTimer = null
const searchCim = () => {
  clearTimeout(cimTimer)
  cimTimer = setTimeout(async () => {
    if (cimQuery.value.length < 2) { cimResults.value = []; return }
    cimResults.value = await searchCIM10(cimQuery.value)
  }, 300)
}

const load = async () => {
  const data = await getConsultations(null, page.value, 25)
  consultations.value = data?.items || []
  totalPages.value = data?.pages || 1
  totalItems.value = data?.total || 0
}

const goToPage = (p) => {
  if (p < 1 || p > totalPages.value) return
  page.value = p
  load()
}

const submit = async () => {
  await createConsultation({
    patient_id: Number(form.value.patient_id),
    medecin_id: Number(form.value.medecin_id),
    cim10_id: form.value.cim10_id ? Number(form.value.cim10_id) : null,
    motif: form.value.motif,
    notes: form.value.notes,
  })
  showForm.value = false
  await load()
}

const cloturer = async (id) => {
  await cloturerConsultation(id)
  await load()
}

onMounted(async () => {
  await load()
  patients.value = await getPatients()
  medecins.value = await getDoctors()
})
</script>
