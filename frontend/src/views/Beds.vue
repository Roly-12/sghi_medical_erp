<template>
  <div class="space-y-6">
    <div class="flex items-center justify-between">
      <div>
        <h2 class="text-2xl font-semibold text-slate-900">Gestion des lits</h2>
        <p class="text-sm text-slate-500">Occupation et disponibilité des lits</p>
      </div>
    </div>

    <div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
      <div v-for="lit in lits" :key="lit.id" class="rounded-3xl border border-slate-200 bg-white p-6 shadow-sm">
        <div class="flex items-center justify-between">
          <div>
            <h3 class="font-semibold text-slate-900">Lit {{ lit.numero }}</h3>
            <p class="text-sm text-slate-500">Chambre {{ lit.chambre }} — {{ lit.service }}</p>
          </div>
          <span :class="lit.occupe ? 'bg-red-100 text-red-700' : 'bg-emerald-100 text-emerald-700'" class="rounded-full px-3 py-1 text-xs font-semibold">
            {{ lit.occupe ? 'Occupé' : 'Libre' }}
          </span>
        </div>
        <div class="mt-4 flex gap-2">
          <button v-if="!lit.occupe" @click="occupy(lit.id)" class="rounded-lg bg-indigo-600 px-3 py-1 text-xs text-white">Occuper</button>
          <button v-else @click="free(lit.id)" class="rounded-lg bg-slate-600 px-3 py-1 text-xs text-white">Libérer</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getBeds, occupyBed, freeBed } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const lits = ref([])

const load = async () => {
  try {
    lits.value = await getBeds()
  } catch (e) {
    notifyError(e.error || 'Erreur chargement lits')
  }
}

const occupy = async (id) => {
  try {
    await occupyBed(id)
    notifySuccess('Lit occupé')
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur occupation lit')
  }
}

const free = async (id) => {
  try {
    await freeBed(id)
    notifySuccess('Lit libéré')
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur libération lit')
  }
}

onMounted(load)
</script>
