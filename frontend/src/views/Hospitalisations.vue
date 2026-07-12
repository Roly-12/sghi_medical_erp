<template>
  <div class="space-y-6">
    <div class="sghi-page-header">
      <div>
        <h2 class="sghi-title-responsive">Hospitalisations</h2>
        <p class="text-sm text-slate-500">Admissions et sorties patients</p>
      </div>
      <button @click="showForm = !showForm" class="rounded-xl bg-indigo-600 px-4 py-2 text-white text-sm whitespace-nowrap">
        {{ showForm ? 'Fermer' : '+ Nouvelle admission' }}
      </button>
    </div>

    <div v-if="showForm" class="rounded-2xl border bg-white p-4 sm:p-6">
      <form class="sghi-form-grid" @submit.prevent="submit">
        <select v-model="form.patient_id" class="sghi-input" required>
          <option value="">Patient</option>
          <option v-for="p in patients" :key="p.id" :value="p.id">{{ p.nom }} {{ p.prenom }}</option>
        </select>
        <select v-model="form.lit_id" class="sghi-input" required>
          <option value="">Lit disponible</option>
          <option v-for="l in availableBeds" :key="l.id" :value="l.id">Lit {{ l.numero }} — {{ l.service }}</option>
        </select>
        <select v-model="form.medecin_id" class="sghi-input" required>
          <option value="">Médecin référent</option>
          <option v-for="m in doctors" :key="m.id" :value="m.id">Dr {{ m.nom }} {{ m.prenom }}</option>
        </select>
        <input v-model="form.motif" placeholder="Motif" class="sghi-input" required />
        <input v-model="form.date_sortie_prevue" type="date" class="sghi-input" />
        <button type="submit" class="col-span-1 md:col-span-2 rounded-xl bg-green-600 py-2 text-white">Hospitaliser</button>
      </form>
    </div>

    <div class="overflow-hidden rounded-3xl border bg-white shadow-sm">
      <div class="sghi-table-wrap">
        <table class="min-w-full text-left text-sm">
          <thead class="bg-slate-50">
            <tr>
              <th class="px-3 sm:px-6 py-3 sm:py-4">Patient</th>
              <th class="px-3 sm:px-6 py-3 sm:py-4 sghi-col-hide-sm">Lit</th>
              <th class="px-3 sm:px-6 py-3 sm:py-4 sghi-col-hide-md">Médecin</th>
              <th class="px-3 sm:px-6 py-3 sm:py-4">Statut</th>
              <th class="px-3 sm:px-6 py-3 sm:py-4">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="!hospitalisations.length">
              <td colspan="5" class="p-8 text-center text-gray-400">Aucune hospitalisation</td>
            </tr>
            <tr v-for="h in hospitalisations" :key="h.id" class="border-t hover:bg-slate-50">
              <td class="px-3 sm:px-6 py-3 sm:py-4 sghi-cell-truncate">{{ h.patient }}</td>
              <td class="px-3 sm:px-6 py-3 sm:py-4 sghi-col-hide-sm">{{ h.lit }}</td>
              <td class="px-3 sm:px-6 py-3 sm:py-4 sghi-col-hide-md sghi-cell-truncate">{{ h.medecin }}</td>
              <td class="px-3 sm:px-6 py-3 sm:py-4">
                <span :class="h.statut === 'ACTIVE' ? 'bg-green-100 text-green-700' : 'bg-gray-100 text-gray-600'"
                  class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium">
                  {{ h.statut }}
                </span>
              </td>
              <td class="px-3 sm:px-6 py-3 sm:py-4">
                <div class="flex flex-wrap gap-1.5">
                  <button v-if="h.statut === 'ACTIVE'" @click="discharge(h.id)" class="text-xs text-red-600 hover:underline">Sortie</button>
                  <button v-if="h.statut === 'ACTIVE'" @click="openTransfer(h)" class="text-xs text-indigo-600 hover:underline">Transfert</button>
                  <button v-if="h.statut === 'ACTIVE'" @click="autoFacture(h.id)" class="text-xs text-green-600 hover:underline">Facturer</button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <div v-if="transferModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div class="bg-white rounded-xl p-5 w-full max-w-md space-y-3">
        <h3 class="font-semibold">Transfert — {{ transferModal.patient }}</h3>
        <select v-model="transferForm.lit_destination_id" class="sghi-input" required>
          <option value="">Lit destination</option>
          <option v-for="l in availableBeds" :key="l.id" :value="l.id">Lit {{ l.numero }}</option>
        </select>
        <select v-model="transferForm.service_destination_id" class="sghi-input" required>
          <option value="">Service destination</option>
          <option v-for="s in services" :key="s.id" :value="s.id">{{ s.nom }}</option>
        </select>
        <input v-model="transferForm.motif" placeholder="Motif transfert" class="sghi-input" />
        <div class="flex flex-wrap gap-2 justify-end">
          <button @click="transferModal = null" class="px-4 py-2 border rounded-lg text-sm">Annuler</button>
          <button @click="submitTransfer" class="px-4 py-2 bg-indigo-600 text-white rounded-lg text-sm">Transférer</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import {
  getHospitalisations, createHospitalisation, dischargePatient, transferHospitalisation,
  getPatients, getAvailableBeds, getDoctors, getServices, facturerHospitalisation,
} from '../api'
import { notifySuccess, notifyError, confirmAction } from '../utils/notify'

const hospitalisations = ref([])
const patients = ref([])
const availableBeds = ref([])
const doctors = ref([])
const services = ref([])
const showForm = ref(false)
const page = ref(1)
const totalPages = ref(1)
const totalItems = ref(0)
const transferModal = ref(null)
const transferForm = ref({ lit_destination_id: '', service_destination_id: '', motif: 'Transfert interne' })
const form = ref({ patient_id: '', lit_id: '', medecin_id: '', motif: 'Consultation', date_sortie_prevue: '' })

const load = async () => {
  const data = await getHospitalisations(page.value)
  hospitalisations.value = data?.items || []
  totalPages.value = data?.pages || 1
  totalItems.value = data?.total || 0
}

const goToPage = (p) => {
  if (p < 1 || p > totalPages.value) return
  page.value = p
  load()
}

const loadFormData = async () => {
  patients.value = await getPatients()
  availableBeds.value = await getAvailableBeds()
  doctors.value = await getDoctors()
  services.value = await getServices()
}

const submit = async () => {
  try {
    await createHospitalisation({
      patient_id: Number(form.value.patient_id),
      lit_id: Number(form.value.lit_id),
      medecin_id: Number(form.value.medecin_id),
      motif: form.value.motif,
      date_sortie_prevue: form.value.date_sortie_prevue || undefined,
    })
    showForm.value = false
    await load()
    availableBeds.value = await getAvailableBeds()
  } catch (e) {
    notifyError(e.error || e.detail || 'Erreur hospitalisation')
  }
}

const discharge = async (id) => {
  if (!await confirmAction('Le lit sera libéré automatiquement.', { title: 'Confirmer la sortie du patient ?' })) return
  try {
    await dischargePatient(id)
    await load()
    availableBeds.value = await getAvailableBeds()
    notifySuccess('Sortie enregistrée')
  } catch (e) {
    notifyError(e.error || 'Erreur sortie patient')
  }
}

const openTransfer = (h) => {
  transferModal.value = h
  transferForm.value = { lit_destination_id: '', service_destination_id: '', motif: 'Transfert interne' }
}

const submitTransfer = async () => {
  try {
    await transferHospitalisation(transferModal.value.id, {
      lit_destination_id: Number(transferForm.value.lit_destination_id),
      service_destination_id: Number(transferForm.value.service_destination_id),
      motif: transferForm.value.motif,
    })
    transferModal.value = null
    await load()
    availableBeds.value = await getAvailableBeds()
  } catch (e) {
    notifyError(e.error || 'Erreur transfert')
  }
}

const autoFacture = async (id) => {
  try {
    const res = await facturerHospitalisation(id)
    notifySuccess(res.message || `Facture ${res.numero_facture || ''} générée`)
  } catch (e) {
    notifyError(e.error || 'Erreur facturation auto')
  }
}

onMounted(async () => {
  await load()
  await loadFormData()
})
</script>
