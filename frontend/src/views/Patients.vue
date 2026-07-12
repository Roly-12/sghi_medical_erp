<template>
  <div class="space-y-6">
    <div class="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
      <div>
        <h2 class="sghi-title-responsive text-slate-900">Patients</h2>
        <p class="text-sm text-slate-500">Gestion des dossiers patients</p>
      </div>
      <button @click="showForm = !showForm" class="rounded-xl bg-indigo-600 px-4 py-2 text-white">
        {{ showForm ? 'Fermer' : '+ Nouveau patient' }}
      </button>
    </div>

    <div v-if="showForm" class="rounded-2xl border bg-white p-6 shadow-sm">
      <h3 class="mb-4 font-semibold">{{ editingId ? 'Modifier' : 'Créer' }} un patient</h3>
      <p v-if="editingVersion" class="mb-3 text-xs text-slate-500 rounded-lg bg-slate-50 px-3 py-2 border">
        Verrouillage optimiste — version dossier : <strong>v{{ editingVersion }}</strong>
        (rechargez si un collègue a modifié entre-temps)
      </p>
      <form class="sghi-form-grid" @submit.prevent="submit">
        <input v-model="form.nom" placeholder="Nom" class="rounded-lg border px-3 py-2" required />
        <input v-model="form.prenom" placeholder="Prénom" class="rounded-lg border px-3 py-2" required />
        <input v-model="form.telephone" placeholder="Téléphone" class="rounded-lg border px-3 py-2" required />
        <input v-model="form.email" placeholder="Email" type="email" class="rounded-lg border px-3 py-2" />
        <button type="submit" class="md:col-span-2 rounded-xl bg-green-600 py-2 text-white">Enregistrer</button>
      </form>
    </div>

    <div class="overflow-hidden rounded-3xl border border-slate-200 bg-white shadow-sm">
      <div class="overflow-x-auto">
        <table class="min-w-full text-left text-sm text-slate-600">
          <thead class="bg-slate-50 text-slate-700">
            <tr>
              <th class="px-6 py-4">Nom</th>
              <th class="px-6 py-4 hidden sm:table-cell">Téléphone</th>
              <th class="px-6 py-4 hidden md:table-cell">Email</th>
              <th class="px-6 py-4">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="patient in patients" :key="patient.id" class="border-t border-slate-100 hover:bg-slate-50">
              <td class="px-6 py-4 font-medium text-slate-900">
                {{ patient.nom }} {{ patient.prenom }}
                <div class="sm:hidden text-xs text-slate-400 mt-0.5">{{ patient.telephone }}</div>
              </td>
              <td class="px-6 py-4 hidden sm:table-cell">{{ patient.telephone }}</td>
              <td class="px-6 py-4 hidden md:table-cell">{{ patient.email || '-' }}</td>
              <td class="px-6 py-4 space-x-2">
                <button @click="editPatient(patient)" class="text-indigo-600">Modifier</button>
                <button @click="removePatient(patient.id)" class="text-red-600">Supprimer</button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <div v-if="total > pageSize" class="flex flex-col sm:flex-row justify-between items-start sm:items-center gap-2 px-4 sm:px-6 py-4 border-t">
        <span class="text-sm text-slate-500">{{ patients.length }} / {{ total }} patients</span>
        <div class="flex gap-2">
          <button :disabled="page <= 1" @click="changePage(page - 1)" class="px-3 py-1 border rounded-lg disabled:opacity-40">Préc.</button>
          <span class="px-2 py-1">Page {{ page }}</span>
          <button :disabled="page * pageSize >= total" @click="changePage(page + 1)" class="px-3 py-1 border rounded-lg disabled:opacity-40">Suiv.</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getPatientsPaginated, createPatient, updatePatient, deletePatient } from '../api'
import { notifyError, confirmAction } from '../utils/notify'

const patients = ref([])
const page = ref(1)
const pageSize = 20
const total = ref(0)
const showForm = ref(false)
const editingId = ref(null)
const editingVersion = ref(null)
const form = ref({ nom: '', prenom: '', telephone: '', email: '' })

const load = async () => {
  const data = await getPatientsPaginated(page.value, pageSize)
  patients.value = data.items
  total.value = data.total
}

const changePage = async (p) => {
  page.value = p
  await load()
}

const resetForm = () => {
  editingId.value = null
  editingVersion.value = null
  form.value = { nom: '', prenom: '', telephone: '', email: '' }
}

const editPatient = (patient) => {
  editingId.value = patient.id
  editingVersion.value = patient.version ?? 1
  form.value = { nom: patient.nom, prenom: patient.prenom, telephone: patient.telephone, email: patient.email || '' }
  showForm.value = true
}

const submit = async () => {
  try {
    if (editingId.value) {
      await updatePatient(editingId.value, form.value, editingVersion.value)
    } else {
      await createPatient(form.value)
    }
    showForm.value = false
    resetForm()
    await load()
  } catch (e) {
    const msg = e.error || e.detail || 'Erreur lors de l\'enregistrement'
    if (e.current_version != null) {
      editingVersion.value = e.current_version
      notifyError(`${msg} — version serveur : v${e.current_version}`)
    } else {
      notifyError(msg)
    }
  }
}

const removePatient = async (id) => {
  if (!await confirmAction('Cette action est irréversible.', { title: 'Supprimer ce patient ?', confirmLabel: 'Supprimer', variant: 'danger' })) return
  try {
    await deletePatient(id)
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur suppression')
  }
}

onMounted(load)
</script>
