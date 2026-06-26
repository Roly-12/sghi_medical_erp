<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold">RH — Personnel & planning</h2>
    <div class="grid gap-6 lg:grid-cols-2">
      <div class="rounded-xl border bg-white p-6">
        <h3 class="font-semibold mb-4">Personnel</h3>
        <ul class="space-y-2 text-sm">
          <li v-for="p in personnel" :key="p.id" class="border-b pb-2">
            <strong>{{ p.nom }}</strong> — {{ p.poste }}
            <span v-if="p.est_chef_equipe" class="text-indigo-600 text-xs"> (Chef d'équipe)</span>
            <br /><span class="text-gray-500">{{ p.service || 'Sans service' }}</span>
          </li>
        </ul>
      </div>
      <div class="rounded-xl border bg-white p-6">
        <h3 class="font-semibold mb-4">Planning de garde</h3>
        <ul class="space-y-2 text-sm">
          <li v-for="g in planning" :key="g.id" class="border-b pb-2">
            <strong>{{ g.personnel }}</strong> — {{ g.service }}<br />
            {{ new Date(g.date_debut).toLocaleString('fr-FR') }} → {{ new Date(g.date_fin).toLocaleString('fr-FR') }}
          </li>
          <li v-if="!planning.length" class="text-gray-500">Aucune garde planifiée</li>
        </ul>
      </div>
    </div>
  </div>
</template>
<script setup>
import { ref, onMounted } from 'vue'
import { getPersonnel, getPlanning } from '../api'
const personnel = ref([]), planning = ref([])
onMounted(async () => {
  personnel.value = await getPersonnel()
  planning.value = await getPlanning()
})
</script>
