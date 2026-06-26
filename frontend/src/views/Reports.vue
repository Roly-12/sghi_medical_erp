<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold">Rapports & statistiques</h2>
    <div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <div v-for="card in cards" :key="card.label" class="rounded-xl border bg-white p-6 shadow-sm">
        <p class="text-sm text-gray-500">{{ card.label }}</p>
        <p class="text-3xl font-bold mt-2" :class="card.color">{{ card.value }}</p>
      </div>
    </div>
    <div class="rounded-xl border bg-white p-6">
      <h3 class="font-semibold mb-4">Exports PDF</h3>
      <p class="text-sm text-gray-600 mb-4">Téléchargez les factures depuis la page Facturation (icône PDF).</p>
      <router-link to="/billing" class="text-indigo-600 hover:underline">→ Aller à la facturation</router-link>
    </div>
  </div>
</template>
<script setup>
import { ref, computed, onMounted } from 'vue'
import { getReports } from '../api'
import { formatFCFA } from '../utils/money'
const data = ref({})
onMounted(async () => { data.value = await getReports() })
const cards = computed(() => [
  { label: 'Patients', value: data.value.total_patients ?? 0, color: 'text-blue-600' },
  { label: 'Hospitalisations actives', value: data.value.hospitalisations_actives ?? 0, color: 'text-green-600' },
  { label: 'Lits occupés', value: `${data.value.lits_occupes ?? 0}/${data.value.total_lits ?? 0}`, color: 'text-orange-600' },
  { label: 'Chiffre d\'affaires', value: formatFCFA(data.value.chiffre_affaires ?? 0), color: 'text-indigo-600' },
  { label: 'Factures en attente', value: data.value.factures_en_attente ?? 0, color: 'text-yellow-600' },
  { label: 'Examens en cours', value: data.value.examens_en_cours ?? 0, color: 'text-purple-600' },
  { label: 'Produits critiques', value: data.value.produits_critiques ?? 0, color: 'text-red-600' },
])
</script>
