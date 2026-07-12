<template>
  <div class="space-y-6">
    <div class="sghi-page-header">
      <div>
        <h2 class="sghi-title-responsive">Prescriptions</h2>
        <p class="text-sm text-slate-500">Gestion des ordonnances médicales</p>
      </div>
      <button @click="showForm = !showForm" class="rounded-xl bg-indigo-600 px-4 py-2 text-white text-sm whitespace-nowrap">
        {{ showForm ? 'Fermer' : '+ Nouvelle' }}
      </button>
    </div>

    <div v-if="showForm" class="rounded-xl border bg-white p-4 sm:p-6">
      <form class="sghi-form-grid" @submit.prevent="submit">
        <select v-model="form.hospitalisation_id" required class="sghi-input">
          <option value="">Hospitalisation active</option>
          <option v-for="h in hospis" :key="h.id" :value="h.id">{{ h.patient }} — {{ h.lit }}</option>
        </select>
        <select v-model="form.medecin_id" required class="sghi-input">
          <option value="">Médecin</option>
          <option v-for="m in medecins" :key="m.id" :value="m.id">Dr {{ m.nom }}</option>
        </select>
        <textarea v-model="form.instructions" class="sghi-input col-span-1 md:col-span-2" placeholder="Instructions" required rows="3"></textarea>
        <button type="submit" class="col-span-1 md:col-span-2 bg-green-600 text-white py-2 rounded-xl">Prescrire</button>
      </form>
    </div>

    <div class="overflow-hidden rounded-2xl border bg-white">
      <div class="sghi-table-wrap">
        <table class="min-w-full text-sm">
          <thead class="bg-gray-50">
            <tr>
              <th class="p-3 sm:p-4 text-left">Patient</th>
              <th class="p-3 sm:p-4 text-left sghi-col-hide-sm">Médecin</th>
              <th class="p-3 sm:p-4 text-left">Statut</th>
              <th class="p-3 sm:p-4 text-left">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="!prescriptions.length">
              <td colspan="4" class="p-8 text-center text-gray-400">Aucune prescription</td>
            </tr>
            <tr v-for="p in prescriptions" :key="p.id" class="border-t hover:bg-slate-50">
              <td class="p-3 sm:p-4 sghi-cell-truncate">{{ p.patient }}</td>
              <td class="p-3 sm:p-4 sghi-col-hide-sm sghi-cell-truncate">{{ p.medecin }}</td>
              <td class="p-3 sm:p-4">
                <span class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium"
                  :class="{
                    'bg-green-100 text-green-700': p.statut === 'VALIDEE',
                    'bg-yellow-100 text-yellow-700': p.statut === 'BROUILLON',
                    'bg-gray-100 text-gray-600': p.statut === 'SIGNEE'
                  }">
                  {{ p.statut }}<span v-if="p.verrouillee"> 🔒</span>
                </span>
              </td>
              <td class="p-3 sm:p-4 space-x-2 whitespace-nowrap">
                <button v-if="p.statut === 'BROUILLON'" @click="valider(p.id)" class="text-green-600 text-xs hover:underline">Valider</button>
                <button v-if="p.statut === 'VALIDEE' && !p.verrouillee" @click="signer(p.id)" class="text-indigo-600 text-xs hover:underline">Signer</button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>
<script setup>
import { ref, onMounted } from 'vue'
import { getPrescriptions, createPrescription, validerPrescription, signerPrescription, getActiveHospitalisations, getDoctors, formatApiError } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'
const prescriptions = ref([]), hospis = ref([]), medecins = ref([])
const showForm = ref(false)
const form = ref({ hospitalisation_id: '', medecin_id: '', instructions: '', lignes: [] })
const load = async () => {
  const data = await getPrescriptions()
  prescriptions.value = data?.items || []
  hospis.value = await getActiveHospitalisations()
  medecins.value = await getDoctors()
}
const submit = async () => {
  try {
    await createPrescription({
      hospitalisation_id: Number(form.value.hospitalisation_id),
      medecin_id: Number(form.value.medecin_id),
      instructions: form.value.instructions,
      lignes: [],
    })
    showForm.value = false
    form.value = { hospitalisation_id: '', medecin_id: '', instructions: '', lignes: [] }
    notifySuccess('Prescription créée')
    await load()
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible de créer la prescription'))
  }
}
const valider = async (id) => {
  try { await validerPrescription(id); await load() } catch (e) { notifyError(formatApiError(e)) }
}
const signer = async (id) => {
  try { await signerPrescription(id, {}); await load() } catch (e) { notifyError(formatApiError(e)) }
}
onMounted(load)
</script>
