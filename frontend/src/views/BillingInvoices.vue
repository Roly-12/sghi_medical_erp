<template>
  <div class="p-6">
    <h1 class="text-2xl font-bold mb-6">Facturation</h1>
    
    <div class="bg-white rounded-lg shadow">
      <div class="p-4 border-b">
        <h2 class="text-lg font-semibold">Liste des factures</h2>
      </div>
      <div class="p-4">
        <div v-if="loading" class="text-center py-8">Chargement...</div>
        <div v-else-if="invoices.length === 0" class="text-center py-8 text-gray-500">
          Aucune facture trouvée
        </div>
        <table v-else class="w-full">
          <thead class="bg-gray-50">
            <tr>
              <th class="px-4 py-2 text-left">N° Facture</th>
              <th class="px-4 py-2 text-left">Patient</th>
              <th class="px-4 py-2 text-left">Montant</th>
              <th class="px-4 py-2 text-left">Statut</th>
              <th class="px-4 py-2 text-left">Date</th>
              <th class="px-4 py-2 text-left">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="invoice in invoices" :key="invoice.id" class="border-t">
              <td class="px-4 py-2">{{ invoice.numero_facture }}</td>
              <td class="px-4 py-2">{{ invoice.patient }}</td>
              <td class="px-4 py-2">{{ formatFCFA(invoice.montant_apres_reduction) }}</td>
              <td class="px-4 py-2">
                <span :class="getStatusClass(invoice.statut)" class="px-2 py-1 rounded-full text-xs">
                  {{ getStatusLabel(invoice.statut) }}
                </span>
              </td>
              <td class="px-4 py-2">{{ new Date(invoice.date_creation).toLocaleDateString() }}</td>
              <td class="px-4 py-2">
                <button class="text-blue-600 hover:text-blue-800 mr-2">
                  Voir
                </button>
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
import { getFactures } from '../api'
import { formatFCFA } from '../utils/money'

const loading = ref(false)
const invoices = ref([])

const getStatusClass = (status) => {
  const classes = {
    'PAYEE': 'bg-green-100 text-green-800',
    'EN_ATTENTE': 'bg-yellow-100 text-yellow-800',
    'PARTIELLEMENT_PAYEE': 'bg-blue-100 text-blue-800',
    'ANNULEE': 'bg-red-100 text-red-800',
    'BROUILLON': 'bg-gray-100 text-gray-800'
  }
  return classes[status] || 'bg-gray-100 text-gray-800'
}

const getStatusLabel = (status) => {
  const labels = {
    'PAYEE': 'Payée',
    'EN_ATTENTE': 'En attente',
    'PARTIELLEMENT_PAYEE': 'Partiellement payée',
    'ANNULEE': 'Annulée',
    'BROUILLON': 'Brouillon'
  }
  return labels[status] || status
}

onMounted(async () => {
  loading.value = true
  try {
    const response = await getFactures()
    invoices.value = response
  } catch (error) {
    console.error('Erreur chargement factures:', error)
  } finally {
    loading.value = false
  }
})
</script>