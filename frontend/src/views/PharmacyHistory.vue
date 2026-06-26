<template>
  <div class="p-6">
    <h1 class="text-2xl font-bold mb-6">Historique des mouvements</h1>
    
    <div class="bg-white rounded-lg shadow overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full">
          <thead class="bg-gray-50">
            <tr>
              <th class="px-4 py-2 text-left">Date</th>
              <th class="px-4 py-2 text-left">Produit</th>
              <th class="px-4 py-2 text-left">Type</th>
              <th class="px-4 py-2 text-center">Qté</th>
              <th class="px-4 py-2 text-left">Motif</th>
              <th class="px-4 py-2 text-left">Utilisateur</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="m in mouvements" :key="m.id" class="border-t">
              <td class="px-4 py-2">{{ new Date(m.date).toLocaleString() }}</td>
              <td class="px-4 py-2 font-medium">{{ m.produit }}</td>
              <td class="px-4 py-2">
                <span :class="m.type === 'ENTREE' ? 'text-green-600' : 'text-red-600'">
                  {{ m.type }}
                </span>
              </td>
              <td class="px-4 py-2 text-center">{{ m.quantite }}</td>
              <td class="px-4 py-2">{{ m.motif }}</td>
              <td class="px-4 py-2">{{ m.utilisateur }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getPharmacyMovements } from '../api'

const mouvements = ref([])

onMounted(async () => {
  try {
    mouvements.value = await getPharmacyMovements()
  } catch (error) {
    console.error(error)
  }
})
</script>