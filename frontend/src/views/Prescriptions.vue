<template>
  <div class="space-y-6">
    <div class="flex justify-between">
      <h2 class="text-2xl font-semibold">Prescriptions</h2>
      <button @click="showForm = !showForm" class="rounded-xl bg-indigo-600 px-4 py-2 text-white">+ Nouvelle</button>
    </div>
    <div v-if="showForm" class="rounded-xl border bg-white p-6">
      <form class="grid gap-3 md:grid-cols-2" @submit.prevent="submit">
        <select v-model="form.hospitalisation_id" required class="border rounded-lg px-3 py-2">
          <option value="">Hospitalisation active</option>
          <option v-for="h in hospis" :key="h.id" :value="h.id">{{ h.patient }} — {{ h.lit }}</option>
        </select>
        <select v-model="form.medecin_id" required class="border rounded-lg px-3 py-2">
          <option value="">Médecin</option>
          <option v-for="m in medecins" :key="m.id" :value="m.id">Dr {{ m.nom }}</option>
        </select>
        <textarea v-model="form.instructions" class="md:col-span-2 border rounded-lg px-3 py-2" placeholder="Instructions" required rows="3"></textarea>
        <button type="submit" class="md:col-span-2 bg-green-600 text-white py-2 rounded-xl">Prescrire</button>
      </form>
    </div>
    <table class="min-w-full rounded-xl border bg-white text-sm">
      <thead class="bg-gray-50"><tr><th class="p-4 text-left">Patient</th><th class="p-4">Médecin</th><th class="p-4">Statut</th><th class="p-4">Actions</th></tr></thead>
      <tbody>
        <tr v-for="p in prescriptions" :key="p.id" class="border-t">
          <td class="p-4">{{ p.patient }}</td>
          <td class="p-4">{{ p.medecin }}</td>
          <td class="p-4">{{ p.statut }}{{ p.verrouillee ? ' 🔒' : '' }}</td>
          <td class="p-4 space-x-2">
            <button v-if="p.statut === 'BROUILLON'" @click="valider(p.id)" class="text-green-600">Valider</button>
            <button v-if="p.statut === 'VALIDEE' && !p.verrouillee" @click="signer(p.id)" class="text-indigo-600">Signer</button>
          </td>
        </tr>
      </tbody>
    </table>
  </div>
</template>
<script setup>
import { ref, onMounted } from 'vue'
import { getPrescriptions, createPrescription, validerPrescription, signerPrescription, getActiveHospitalisations, getDoctors } from '../api'
const prescriptions = ref([]), hospis = ref([]), medecins = ref([])
const showForm = ref(false)
const form = ref({ hospitalisation_id: '', medecin_id: '', instructions: '', lignes: [] })
const load = async () => {
  prescriptions.value = await getPrescriptions()
  hospis.value = await getActiveHospitalisations()
  medecins.value = await getDoctors()
}
const submit = async () => {
  await createPrescription({
    hospitalisation_id: Number(form.value.hospitalisation_id),
    medecin_id: Number(form.value.medecin_id),
    instructions: form.value.instructions,
    lignes: [],
  })
  showForm.value = false
  await load()
}
const valider = async (id) => { await validerPrescription(id); await load() }
const signer = async (id) => { await signerPrescription(id, {}); await load() }
onMounted(load)
</script>
