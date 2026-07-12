<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Secrétariat médical</h1>
      <p class="sghi-page-subtitle">Accueil, agenda, consultations et facturation — votre poste de gestion CHU.</p>
    </div>

    <!-- Stats Secrétariat -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted">Patients enregistrés</p>
        <p class="text-2xl font-bold text-sghi-ink">{{ stats.patients }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-sghi-teal">
        <p class="text-xs text-sghi-muted">RDV aujourd'hui</p>
        <p class="text-2xl font-bold text-sghi-teal">{{ stats.rdv }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-yellow-500">
        <p class="text-xs text-sghi-muted">Factures en attente</p>
        <p class="text-2xl font-bold text-yellow-600">{{ stats.factures }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-purple-500">
        <p class="text-xs text-sghi-muted">Médecins actifs</p>
        <p class="text-2xl font-bold text-purple-600">{{ stats.medecins }}</p>
      </div>
    </div>

    <!-- Graphiques Secrétaire -->
    <RoleStatsCharts role="SECRETAIRE" :stats="stats" />

    <!-- Cartes -->
    <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
      <router-link
        v-for="card in cards"
        :key="card.to"
        :to="card.to"
        class="sghi-card sghi-card-hover p-4 sm:p-6 group block"
      >
        <div class="w-11 h-11 rounded-xl bg-sghi-teal-soft text-sghi-teal flex items-center justify-center mb-4 group-hover:bg-sghi-teal group-hover:text-white transition">
          <span class="material-symbols-outlined">{{ card.icon }}</span>
        </div>
        <h3 class="font-display font-semibold text-sghi-ink">{{ card.title }}</h3>
        <p class="text-sm text-sghi-muted mt-1">{{ card.desc }}</p>
      </router-link>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getPatients, getDoctors, getAgendaRendezVous, getFacturesStats, formatApiError } from '../api'
import { notifyError } from '../utils/notify'
import RoleStatsCharts from '../components/RoleStatsCharts.vue'

const stats = ref({ patients: 0, rdv: 0, factures: 0, medecins: 0 })

const cards = [
  { to: '/agenda', icon: 'calendar_month', title: 'Agenda RDV', desc: 'Confirmer et planifier les rendez-vous patients.' },
  { to: '/consultations', icon: 'stethoscope', title: 'Consultations', desc: 'Enregistrer les passages et orientations.' },
  { to: '/patients', icon: 'groups', title: 'Dossiers patients', desc: 'Rechercher et mettre à jour les fiches.' },
  { to: '/pharmacie/commandes', icon: 'shopping_cart', title: 'Commandes pharmacie', desc: 'Suivre les commandes en ligne des patients.' },
  { to: '/billing', icon: 'receipt_long', title: 'Facturation', desc: 'Émettre factures, assurances et paiements.' },
  { to: '/doctors', icon: 'badge', title: 'Annuaire médecins', desc: 'Consulter les praticiens et spécialités.' },
]

onMounted(async () => {
  try {
    const [patients, medecins, rdvs, factStats] = await Promise.all([
      getPatients(),
      getDoctors(),
      getAgendaRendezVous('CONFIRME'),
      getFacturesStats(),
    ])
    stats.value.patients = patients.total ?? (patients.items || patients).length ?? 0
    stats.value.medecins = Array.isArray(medecins) ? medecins.length : (medecins.total ?? 0)
    stats.value.rdv = Array.isArray(rdvs) ? rdvs.length : (rdvs.total ?? 0)
    stats.value.factures = factStats?.en_attente ?? 0
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible de charger les statistiques secrétariat.'))
  }
})
</script>