<template>
  <div class="space-y-6">
    <div>
      <h2 class="text-2xl font-semibold text-slate-900">Pharmacie</h2>
      <p class="text-sm text-slate-500">Inventaire et commandes de médicaments</p>
    </div>
    <div class="glass-card overflow-hidden rounded-3xl border border-slate-200 shadow-sm">
      <table class="min-w-full text-left text-sm text-slate-600">
        <thead class="bg-slate-50 text-slate-700">
          <tr>
            <th class="px-6 py-4">Médicament</th>
            <th class="px-6 py-4">Stock</th>
            <th class="px-6 py-4">Catégorie</th>
            <th class="px-6 py-4">Prix</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="med in meds" :key="med.id" class="border-t border-slate-100 hover:bg-slate-50">
            <td class="px-6 py-4">{{ med.nom }}</td>
            <td class="px-6 py-4">{{ med.stock }}</td>
            <td class="px-6 py-4">{{ med.categorie }}</td>
            <td class="px-6 py-4">{{ med.prix | currency }}</td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
</template>

<script>
import { ref, onMounted } from 'vue'
import { getPharmacyItems } from '../api'

export default {
  setup() {
    const meds = ref([])
    onMounted(async () => {
      meds.value = await getPharmacyItems()
    })
    return { meds }
  }
}
</script>
