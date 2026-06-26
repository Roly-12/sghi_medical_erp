<template>
  <div class="p-6">
    <h1 class="text-2xl font-bold mb-6">Fournisseurs</h1>
    
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Formulaire ajout -->
      <div class="bg-white rounded-lg shadow p-6">
        <h2 class="font-semibold mb-4">Ajouter un fournisseur</h2>
        <form @submit.prevent="submitSupplier">
          <div class="mb-3">
            <input v-model="form.nom" placeholder="Nom" class="w-full border rounded-lg px-3 py-2" required>
          </div>
          <div class="mb-3">
            <input v-model="form.code" placeholder="Code" class="w-full border rounded-lg px-3 py-2" required>
          </div>
          <div class="mb-3">
            <input v-model="form.contact_personne" placeholder="Personne de contact" class="w-full border rounded-lg px-3 py-2" required>
          </div>
          <div class="mb-3">
            <input v-model="form.telephone" placeholder="Téléphone" class="w-full border rounded-lg px-3 py-2" required>
          </div>
          <div class="mb-3">
            <input v-model="form.email" placeholder="Email" type="email" class="w-full border rounded-lg px-3 py-2" required>
          </div>
          <div class="mb-4">
            <textarea v-model="form.adresse" placeholder="Adresse" class="w-full border rounded-lg px-3 py-2" rows="2"></textarea>
          </div>
          <button type="submit" class="w-full bg-indigo-600 text-white py-2 rounded-lg hover:bg-indigo-700 transition">
            Ajouter le fournisseur
          </button>
        </form>
      </div>
      
      <!-- Liste des fournisseurs -->
      <div class="bg-white rounded-lg shadow overflow-hidden">
        <div class="p-4 border-b bg-gray-50 flex justify-between items-center">
          <h2 class="font-semibold">Liste des fournisseurs</h2>
          <span class="text-sm text-gray-500">{{ fournisseurs.length }} fournisseur(s)</span>
        </div>
        <div class="divide-y max-h-96 overflow-y-auto">
          <div v-for="f in fournisseurs" :key="f.id" class="p-4 hover:bg-gray-50 transition">
            <div class="flex justify-between items-start">
              <div class="flex-1">
                <p class="font-medium">{{ f.nom }}</p>
                <p class="text-sm text-gray-600">📞 {{ f.telephone }} | ✉️ {{ f.email }}</p>
                <p class="text-xs text-gray-500 mt-1">📍 {{ f.adresse || 'Adresse non renseignée' }}</p>
                <p class="text-xs text-gray-400 mt-1">Code: {{ f.code }} | Contact: {{ f.contact_personne }}</p>
              </div>
              <button @click="removeSupplier(f.id)" class="text-red-500 hover:text-red-700">
                <svg xmlns="http://www.w3.org/2000/svg" class="h-5 w-5" viewBox="0 0 20 20" fill="currentColor">
                  <path fill-rule="evenodd" d="M9 2a1 1 0 00-.894.553L7.382 4H4a1 1 0 000 2v10a2 2 0 002 2h8a2 2 0 002-2V6a1 1 0 100-2h-3.382l-.724-1.447A1 1 0 0011 2H9zM7 8a1 1 0 012 0v6a1 1 0 11-2 0V8zm5-1a1 1 0 00-1 1v6a1 1 0 102 0V8a1 1 0 00-1-1z" clip-rule="evenodd" />
                </svg>
              </button>
            </div>
          </div>
          <div v-if="fournisseurs.length === 0" class="p-8 text-center text-gray-500">
            Aucun fournisseur enregistré
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getPharmacySuppliers, createSupplier, deleteSupplier } from '../api'
import { notifySuccess, notifyError, confirmAction } from '../utils/notify'

const fournisseurs = ref([])
const form = ref({ 
  nom: '', 
  code: '', 
  contact_personne: '', 
  telephone: '', 
  email: '', 
  adresse: '' 
})

const submitSupplier = async () => {
  try {
    await createSupplier(form.value)
    notifySuccess('Fournisseur ajouté avec succès')
    form.value = { nom: '', code: '', contact_personne: '', telephone: '', email: '', adresse: '' }
    loadData()
  } catch (error) {
    console.error('Erreur:', error)
    notifyError(error.response?.data?.detail || error.message || 'Erreur')
  }
}

const removeSupplier = async (id) => {
  if (!await confirmAction('Cette action est irréversible.', { title: 'Supprimer ce fournisseur ?', confirmLabel: 'Supprimer', variant: 'danger' })) return
  try {
    await deleteSupplier(id)
    notifySuccess('Fournisseur supprimé')
    loadData()
  } catch (error) {
    notifyError('Erreur lors de la suppression')
  }
}

const loadData = async () => {
  try {
    const data = await getPharmacySuppliers()
    fournisseurs.value = Array.isArray(data) ? data : []
  } catch (error) {
    console.error('Erreur chargement:', error)
    fournisseurs.value = []
  }
}

onMounted(loadData)
</script>