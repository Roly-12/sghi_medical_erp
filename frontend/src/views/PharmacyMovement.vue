<template>
  <div class="p-4 sm:p-6">
    <h1 class="text-2xl font-bold mb-6">Mouvement de stock</h1>
    
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <div class="bg-white rounded-lg shadow p-6">
        <h2 class="font-semibold mb-4">Nouveau mouvement</h2>
        <form @submit.prevent="submitMovement">
          <div class="mb-4">
            <label class="block text-sm mb-1">Produit</label>
            <select v-model="form.produit_id" class="w-full border rounded-lg px-3 py-2" required>
              <option value="">Sélectionner</option>
              <option v-for="p in produits" :key="p.id" :value="p.id">
                {{ p.nom }} (Stock: {{ p.quantite_stock }})
              </option>
            </select>
          </div>
          <div class="mb-4">
            <label class="block text-sm mb-1">Type</label>
            <select v-model="form.type_mouvement" class="w-full border rounded-lg px-3 py-2" required>
              <option value="ENTREE">📥 Entrée</option>
              <option value="SORTIE">📤 Sortie</option>
            </select>
          </div>
          <div class="mb-4">
            <label class="block text-sm mb-1">Quantité</label>
            <input type="number" v-model="form.quantite" class="w-full border rounded-lg px-3 py-2" required>
          </div>
          <div class="mb-4">
            <label class="block text-sm mb-1">Motif</label>
            <textarea v-model="form.motif" rows="2" class="w-full border rounded-lg px-3 py-2" required></textarea>
          </div>
          <button type="submit" class="w-full bg-indigo-600 text-white py-2 rounded-lg">
            Enregistrer
          </button>
        </form>
      </div>
      
      <div class="bg-white rounded-lg shadow p-6">
        <h2 class="font-semibold mb-4">Derniers mouvements</h2>
        <div class="space-y-2 max-h-96 overflow-y-auto">
          <div v-for="m in mouvements" :key="m.id" class="border-b py-2">
            <p class="font-medium">{{ m.produit }}</p>
            <p class="text-sm" :class="m.type === 'ENTREE' ? 'text-green-600' : 'text-red-600'">
              {{ m.type }}: {{ m.quantite }} - {{ m.date }}
            </p>
            <p class="text-xs text-gray-500">{{ m.motif }}</p>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getPharmacyProducts, getPharmacyMovements, createPharmacyMovement } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const produits = ref([])
const mouvements = ref([])
const form = ref({ produit_id: '', type_mouvement: 'ENTREE', quantite: 1, motif: '' })

const submitMovement = async () => {
  try {
    await createPharmacyMovement(form.value)
    notifySuccess('Mouvement enregistré')
    form.value = { produit_id: '', type_mouvement: 'ENTREE', quantite: 1, motif: '' }
    loadData()
  } catch (error) {
    notifyError('Erreur: ' + error.message)
  }
}

const loadData = async () => {
  try {
    const productsPage = await getPharmacyProducts(1, 100)
    produits.value = productsPage?.items || []
    mouvements.value = await getPharmacyMovements()
  } catch (error) {
    console.error(error)
  }
}

onMounted(loadData)
</script>