<template>
  <div class="flex flex-col gap-6 w-full">
    <!-- En-tête avec logo et photo -->
    <div class="flex items-center gap-4 pt-2">
      <SiteLogo size="lg" />
      <div class="flex-1">
        <p class="text-xs font-semibold uppercase tracking-wider text-sghi-teal">Espace patient</p>
        <h1 class="font-display text-2xl font-bold text-sghi-ink dark:text-white">
          Bonjour, {{ user.prenom || user.username }}
        </h1>
        <p class="text-sm text-sghi-muted dark:text-gray-400 mt-0.5">CHU · Brazzaville</p>
      </div>
      <!-- Photo de profil patient -->
      <router-link to="/profil" class="relative">
        <div class="w-12 h-12 rounded-full bg-sghi-teal-soft dark:bg-slate-700 flex items-center justify-center overflow-hidden border-2 border-sghi-teal dark:border-teal-500">
          <img 
            v-if="userPhoto" 
            :src="userPhoto" 
            alt="Photo" 
            class="w-full h-full object-cover" 
          />
          <span v-else class="material-symbols-outlined text-2xl text-sghi-teal dark:text-gray-400">person</span>
        </div>
        <span class="absolute -bottom-1 -right-1 bg-sghi-teal dark:bg-teal-600 text-white rounded-full p-0.5">
          <span class="material-symbols-outlined text-xs">edit</span>
        </span>
      </router-link>
    </div>

    <!-- Statistiques rapides en cartes horizontales -->
    <div class="grid grid-cols-2 gap-3">
      <div class="bg-white dark:bg-slate-800 rounded-xl border border-sghi-border dark:border-gray-700 p-4 shadow-sm">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Prochains RDV</p>
        <p class="text-2xl font-bold text-sghi-ink dark:text-white">{{ rdvs.length }}</p>
      </div>
      <div class="bg-white dark:bg-slate-800 rounded-xl border border-sghi-border dark:border-gray-700 p-4 shadow-sm">
        <p class="text-xs text-sghi-muted dark:text-gray-400">Factures en attente</p>
        <p class="text-2xl font-bold text-sghi-ink dark:text-white">{{ pendingInvoices }}</p>
      </div>
    </div>

    <!-- Prochains rendez-vous -->
    <div class="bg-white dark:bg-slate-800 rounded-2xl border border-sghi-border dark:border-gray-700 shadow-sm p-5">
      <div class="flex items-center justify-between mb-3">
        <h2 class="font-semibold text-lg text-sghi-ink dark:text-white">Prochains rendez-vous</h2>
        <router-link to="/rendez-vous" class="text-sm text-sghi-teal dark:text-teal-400 font-medium hover:underline">Voir tout</router-link>
      </div>
      <div v-if="rdvs.length" class="flex flex-col gap-3">
        <div v-for="r in rdvs.slice(0, 3)" :key="r.id" class="flex items-center gap-3 p-3 rounded-xl bg-sghi-sand/50 dark:bg-slate-700/50 border border-sghi-border dark:border-gray-600">
          <span class="material-symbols-outlined text-sghi-teal dark:text-teal-400">event</span>
          <div class="flex-1 min-w-0">
            <p class="font-medium truncate dark:text-white">{{ r.medecin }}</p>
            <p class="text-sm text-sghi-muted dark:text-gray-400">{{ formatDate(r.date_heure) }}</p>
          </div>
          <span class="text-xs px-2 py-1 rounded-full bg-white dark:bg-slate-600 border dark:border-gray-600 dark:text-gray-200">{{ r.statut }}</span>
        </div>
      </div>
      <div v-else class="text-center py-6 text-sghi-muted dark:text-gray-400 text-sm">
        <span class="material-symbols-outlined text-4xl mb-2 block">calendar_month</span>
        Aucun rendez-vous planifié
      </div>
    </div>

    <!-- Statistiques personnelles -->
    <div class="bg-white dark:bg-slate-800 rounded-2xl border border-sghi-border dark:border-gray-700 shadow-sm p-5">
      <div class="flex items-center justify-between mb-3">
        <h2 class="font-semibold text-lg text-sghi-ink dark:text-white">Mes statistiques</h2>
        <span class="text-xs text-sghi-muted dark:text-gray-400">Dernière activité: {{ derniereActivite }}</span>
      </div>
      <div class="sghi-grid-3 gap-3 text-center">
        <div>
          <p class="text-xs text-sghi-muted dark:text-gray-400">Consultations</p>
          <p class="text-xl font-bold text-sghi-ink dark:text-white">{{ mesStats.nb_consultations || 0 }}</p>
        </div>
        <div>
          <p class="text-xs text-sghi-muted dark:text-gray-400">RDV</p>
          <p class="text-xl font-bold text-sghi-ink dark:text-white">{{ mesStats.nb_rdv || 0 }}</p>
        </div>
        <div>
          <p class="text-xs text-sghi-muted dark:text-gray-400">Examens</p>
          <p class="text-xl font-bold text-sghi-ink dark:text-white">{{ mesStats.nb_examens || 0 }}</p>
        </div>
      </div>
    </div>

    <!-- Mes services en grille -->
    <div>
      <h2 class="font-semibold text-lg text-sghi-ink dark:text-white mb-3">Mes services</h2>
      <div class="grid grid-cols-2 gap-3">
        <router-link
          v-for="item in quickLinks"
          :key="item.to"
          :to="item.to"
          class="bg-white dark:bg-slate-800 rounded-xl border border-sghi-border dark:border-gray-700 p-4 hover:border-sghi-teal hover:bg-sghi-teal-soft/30 dark:hover:bg-slate-700 transition text-center"
        >
          <span class="material-symbols-outlined text-sghi-teal dark:text-teal-400 text-2xl">{{ item.icon }}</span>
          <p class="font-semibold text-sm text-sghi-ink dark:text-white mt-1">{{ item.label }}</p>
          <p class="text-xs text-sghi-muted dark:text-gray-400">{{ item.desc }}</p>
        </router-link>
      </div>
    </div>

    <!-- Médecins disponibles avec photos -->
    <div class="bg-white dark:bg-slate-800 rounded-2xl border border-sghi-border dark:border-gray-700 shadow-sm p-5">
      <div class="sghi-page-header mb-4">
        <h2 class="font-semibold text-lg dark:text-white">Médecins disponibles</h2>
        <router-link to="/medecins" class="text-sm text-sghi-teal dark:text-teal-400 font-medium hover:underline">Annuaire</router-link>
      </div>
      <div v-if="doctors.length" class="grid grid-cols-2 gap-3">
        <div v-for="m in doctors.slice(0, 4)" :key="m.id" class="rounded-xl border border-sghi-border dark:border-gray-700 p-3 text-center hover:shadow-md transition">
          <div class="w-14 h-14 rounded-full bg-sghi-teal-soft dark:bg-slate-700 mx-auto flex items-center justify-center overflow-hidden">
            <img v-if="m.photo" :src="m.photo" :alt="m.nom" class="w-full h-full object-cover" />
            <span v-else class="material-symbols-outlined text-sghi-teal dark:text-gray-400 text-2xl">person</span>
          </div>
          <p class="font-semibold text-sm mt-2 dark:text-white">Dr {{ m.nom }}</p>
          <p class="text-xs text-sghi-muted dark:text-gray-400">{{ m.specialite }}</p>
          <router-link :to="{ path: '/rendez-vous', query: { medecin_id: m.id } }" class="mt-2 inline-block text-xs text-sghi-teal dark:text-teal-400 font-semibold hover:underline">
            RDV →
          </router-link>
        </div>
      </div>
      <p v-else class="text-sghi-muted dark:text-gray-400 text-sm text-center py-4">Chargement de l'annuaire...</p>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import SiteLogo from '../components/SiteLogo.vue'
import { getCurrentUser } from '../utils/auth'
import { getMesRendezVous, getPublicDoctors, getFacturesStats, getMesStatistiques, getMe } from '../api'
import { useEventStream } from '../composables/useEventStream'

const raw = getCurrentUser()
const user = computed(() => ({
  username: raw.username,
  prenom: raw.prenom || raw.username?.split('@')[0],
}))

const rdvs = ref([])
const doctors = ref([])
const pendingInvoices = ref(0)
const mesStats = ref({ nb_consultations: 0, nb_rdv: 0, nb_examens: 0 })
const derniereActivite = ref('')
const userPhoto = ref(null)

const quickLinks = [
  { to: '/medecins', icon: 'medical_services', label: 'Annuaire', desc: 'Médecins' },
  { to: '/rendez-vous', icon: 'calendar_month', label: 'Rendez-vous', desc: 'Réserver' },
  { to: '/pharmacie-boutique', icon: 'medication', label: 'Pharmacie', desc: 'Commander' },
  { to: '/messages', icon: 'chat', label: 'Messagerie', desc: 'Contacter' },
  { to: '/billing', icon: 'receipt_long', label: 'Factures', desc: 'Payer' },
  { to: '/mes-resultats', icon: 'science', label: 'Résultats', desc: 'Labo' },
]

const formatDate = (d) => d ? new Date(d).toLocaleString('fr-FR', { dateStyle: 'medium', timeStyle: 'short' }) : '—'

// Charger la photo du patient
const loadUserPhoto = async () => {
  try {
    const data = await getMe()
    userPhoto.value = data.photo || null
  } catch {
    userPhoto.value = null
  }
}

const reloadRdvs = async () => {
  try { rdvs.value = await getMesRendezVous() } catch { /* on garde la liste précédente plutôt que de la vider */ }
}

// Temps réel : un RDV créé ou dont le statut change (confirmé, annulé...) met à
// jour la liste affichée sans que le patient ait besoin de recharger la page.
useEventStream({
  onRdv: () => { reloadRdvs() },
})

onMounted(async () => {
  await loadUserPhoto()

  await reloadRdvs()
  try { doctors.value = await getPublicDoctors() } catch { doctors.value = [] }
  try {
    // On utilise le compteur calculé côté serveur (sur TOUTES les factures du
    // patient), pas seulement la première page — sinon un patient avec plus
    // de 25 factures verrait un nombre de "factures en attente" inexact.
    const stats = await getFacturesStats()
    pendingInvoices.value = stats.en_attente || 0
  } catch { pendingInvoices.value = 0 }
  
  try {
    const stats = await getMesStatistiques()
    mesStats.value = stats
    derniereActivite.value = stats.derniere_activite ? new Date(stats.derniere_activite).toLocaleDateString('fr-FR') : ''
  } catch { mesStats.value = { nb_consultations: 0, nb_rdv: 0, nb_examens: 0 } }
})
</script>