<template>
  <section class="space-y-6">
    <PageHero title="Annuaire des médecins" subtitle="Trouvez un spécialiste au CHU de Brazzaville et réservez en ligne.">
      <div class="mt-5 relative max-w-md">
        <span class="material-symbols-outlined absolute left-3 top-2.5 text-white/50">search</span>
        <input
          v-model="search"
          placeholder="Rechercher par nom ou spécialité..."
          class="w-full pl-10 pr-4 py-2.5 rounded-xl text-sghi-ink sghi-input !bg-white"
        />
      </div>
    </PageHero>

    <div class="flex flex-wrap gap-2">
      <button
        v-for="sp in specialites"
        :key="sp"
        @click="filter = sp"
        class="px-4 py-1.5 rounded-full text-sm font-medium border transition"
        :class="filter === sp ? 'bg-sghi-teal text-white border-sghi-teal shadow-sm' : 'bg-white border-sghi-border hover:border-sghi-teal-light'"
      >{{ sp }}</button>
      <button @click="filter = ''" class="px-4 py-1.5 rounded-full text-sm border bg-white border-sghi-border hover:border-sghi-teal-light">Tous</button>
    </div>

    <div v-if="loading" class="text-center py-16 text-slate-400">Chargement des médecins...</div>
    <div v-else-if="filtered.length === 0" class="text-center py-16 text-slate-400">Aucun médecin trouvé</div>
    <div v-else class="grid md:grid-cols-2 xl:grid-cols-3 gap-6">
      <article
        v-for="m in filtered"
        :key="m.id"
        class="sghi-card sghi-card-hover overflow-hidden"
      >
        <div class="h-1.5 bg-gradient-to-r from-sghi-teal to-sghi-teal-light"></div>
        <div class="p-6">
          <div class="flex items-start gap-4">
            <img v-if="m.photo_url" :src="m.photo_url" :alt="`Dr ${m.nom}`" class="w-16 h-16 rounded-2xl object-cover"/>
            <div v-else class="w-16 h-16 rounded-2xl bg-gradient-to-br from-sghi-teal to-[#0a4a42] text-white flex items-center justify-center text-lg font-bold shrink-0">
              {{ (m.prenom?.[0] || '') + (m.nom?.[0] || '') }}
            </div>
            <div>
              <span class="text-xs font-bold uppercase tracking-wide text-sghi-teal">{{ m.specialite }}</span>
              <h3 class="text-lg font-bold text-sghi-ink mt-0.5 font-display">Dr {{ m.nom }} {{ m.prenom }}</h3>
            </div>
          </div>
          <div class="mt-4 space-y-2 text-sm text-sghi-muted">
            <p v-if="m.telephone" class="flex items-center gap-2">
              <span class="material-symbols-outlined text-base">call</span>{{ m.telephone }}
            </p>
            <p class="flex items-center gap-2">
              <span class="material-symbols-outlined text-base">schedule</span>Sur rendez-vous
            </p>
          </div>
          <router-link
            :to="{ path: '/rendez-vous', query: { medecin_id: m.id } }"
            class="mt-5 sghi-btn-primary w-full !rounded-xl"
          >
            <span class="material-symbols-outlined text-lg">calendar_month</span>
            Prendre rendez-vous
          </router-link>
        </div>
      </article>
    </div>
  </section>
</template>
<script setup>
import { ref, computed, onMounted } from 'vue'
import { getPublicDoctors, getSpecialites } from '../../api'
import PageHero from '../../components/PageHero.vue'

const doctors = ref([])
const specialites = ref([])
const filter = ref('')
const search = ref('')
const loading = ref(true)

const filtered = computed(() => {
  let list = doctors.value
  if (filter.value) list = list.filter(d => d.specialite === filter.value)
  if (search.value.trim()) {
    const q = search.value.toLowerCase()
    list = list.filter(d =>
      `${d.nom} ${d.prenom} ${d.specialite}`.toLowerCase().includes(q)
    )
  }
  return list
})

onMounted(async () => {
  try {
    const [docs, specs] = await Promise.all([getPublicDoctors(), getSpecialites()])
    doctors.value = docs
    specialites.value = specs.specialites || []
  } finally {
    loading.value = false
  }
})
</script>
