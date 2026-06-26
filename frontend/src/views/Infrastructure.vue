<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold">Infrastructure hospitalière</h2>
    <div class="grid gap-6 lg:grid-cols-2">
      <div class="rounded-xl border bg-white p-6">
        <h3 class="font-semibold mb-4">Bâtiments</h3>
        <form @submit.prevent="addBatiment" class="flex gap-2 mb-4">
          <input v-model="batiment.nom" placeholder="Nom" class="flex-1 border rounded-lg px-3 py-2" required />
          <button class="bg-indigo-600 text-white px-4 rounded-lg">Ajouter</button>
        </form>
        <ul class="space-y-1 text-sm"><li v-for="b in batiments" :key="b.id">• {{ b.nom }}</li></ul>
      </div>
      <div class="rounded-xl border bg-white p-6">
        <h3 class="font-semibold mb-4">Services</h3>
        <form @submit.prevent="addService" class="grid gap-2 mb-4">
          <input v-model="service.nom" placeholder="Nom service" class="border rounded-lg px-3 py-2" required />
          <select v-model="service.batiment_id" class="border rounded-lg px-3 py-2" required>
            <option value="">Bâtiment</option>
            <option v-for="b in batiments" :key="b.id" :value="b.id">{{ b.nom }}</option>
          </select>
          <button class="bg-indigo-600 text-white py-2 rounded-lg">Ajouter</button>
        </form>
        <ul class="space-y-1 text-sm"><li v-for="s in services" :key="s.id">• {{ s.nom }} ({{ s.batiment }})</li></ul>
      </div>
      <div class="rounded-xl border bg-white p-6">
        <h3 class="font-semibold mb-4">Chambres & Lits</h3>
        <form @submit.prevent="addChambre" class="grid gap-2 mb-4">
          <input v-model="chambre.numero" placeholder="N° chambre" class="border rounded-lg px-3 py-2" required />
          <select v-model="chambre.service_id" class="border rounded-lg px-3 py-2" required>
            <option value="">Service</option>
            <option v-for="s in services" :key="s.id" :value="s.id">{{ s.nom }}</option>
          </select>
          <button class="bg-indigo-600 text-white py-2 rounded-lg">Ajouter chambre</button>
        </form>
        <form @submit.prevent="addLit" class="grid gap-2">
          <input v-model="lit.numero" placeholder="N° lit" class="border rounded-lg px-3 py-2" required />
          <select v-model="lit.chambre_id" class="border rounded-lg px-3 py-2" required>
            <option value="">Chambre</option>
            <option v-for="c in chambres" :key="c.id" :value="c.id">{{ c.numero }} — {{ c.service }}</option>
          </select>
          <button class="bg-green-600 text-white py-2 rounded-lg">Ajouter lit</button>
        </form>
      </div>
    </div>
  </div>
</template>
<script setup>
import { ref, onMounted } from 'vue'
import { getBatiments, createBatiment, getServices, createService, getChambres, createChambre, createLit } from '../api'
const batiments = ref([]), services = ref([]), chambres = ref([])
const batiment = ref({ nom: '', adresse: '' })
const service = ref({ nom: '', batiment_id: '' })
const chambre = ref({ numero: '', service_id: '', capacite: 2 })
const lit = ref({ numero: '', chambre_id: '' })
const load = async () => {
  batiments.value = await getBatiments()
  services.value = await getServices()
  chambres.value = await getChambres()
}
const addBatiment = async () => { await createBatiment(batiment.value); batiment.value = { nom: '', adresse: '' }; await load() }
const addService = async () => { await createService({ ...service.value, batiment_id: Number(service.value.batiment_id) }); service.value = { nom: '', batiment_id: '' }; await load() }
const addChambre = async () => { await createChambre({ ...chambre.value, service_id: Number(chambre.value.service_id) }); chambre.value = { numero: '', service_id: '', capacite: 2 }; await load() }
const addLit = async () => { await createLit({ ...lit.value, chambre_id: Number(lit.value.chambre_id) }); lit.value = { numero: '', chambre_id: '' } }
onMounted(load)
</script>
