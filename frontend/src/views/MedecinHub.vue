<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Espace médecin</h1>
      <p class="sghi-page-subtitle">Agenda, messages patients et actes cliniques — CHU Brazzaville.</p>
    </div>

    <!-- Stats Médecin -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted">Mes patients</p>
        <p class="text-2xl font-bold text-sghi-ink">{{ stats.mesPatients }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-sghi-teal">
        <p class="text-xs text-sghi-muted">RDV aujourd'hui</p>
        <p class="text-2xl font-bold text-sghi-teal">{{ stats.rdvAujourdhui }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-indigo-500">
        <p class="text-xs text-sghi-muted">Prescriptions</p>
        <p class="text-2xl font-bold text-indigo-600">{{ stats.prescriptions }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-purple-500">
        <p class="text-xs text-sghi-muted">Consultations</p>
        <p class="text-2xl font-bold text-purple-600">{{ stats.consultations }}</p>
      </div>
    </div>

    <!-- Rendez-vous prioritaires (IA) -->
    <div class="sghi-card p-5">
      <div class="sghi-page-header mb-4">
        <div>
          <h3 class="font-semibold text-sghi-ink flex items-center gap-2">
            <span class="material-symbols-outlined text-sghi-teal">smart_toy</span>
            Rendez-vous à traiter
          </h3>
          <p class="text-xs text-sghi-muted mt-1">Triés par ordre de priorité médicale (IA)</p>
        </div>
        <span class="text-xs bg-indigo-100 text-indigo-700 px-2 py-1 rounded-full">
          {{ rendezVousPrioritaires.length }} en attente
        </span>
      </div>
      
      <div v-if="loadingRdv" class="text-center py-8">
        <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-sghi-teal mx-auto"></div>
        <p class="text-sm text-sghi-muted mt-2">Chargement des rendez-vous...</p>
      </div>
      
      <div v-else-if="rendezVousPrioritaires.length === 0" class="text-center py-8">
        <span class="material-symbols-outlined text-4xl text-sghi-muted">event_available</span>
        <p class="text-sm text-sghi-muted mt-2">Aucun rendez-vous en attente</p>
        <p class="text-xs text-slate-400 mt-1">Les nouveaux rendez-vous apparaîtront ici</p>
      </div>
      
      <div v-else class="space-y-3">
        <div 
          v-for="rdv in rendezVousPrioritaires.slice(0, 5)" 
          :key="rdv.id" 
          class="border rounded-xl p-4 hover:shadow-md transition-all duration-200"
          :class="rdv.priorite >= 10 ? 'border-l-4 border-l-red-500 bg-red-50/30' : 'border-l-4 border-l-yellow-500 bg-yellow-50/30'"
        >
          <div class="flex flex-col sm:flex-row sm:justify-between sm:items-start gap-3">
            <div class="flex-1">
              <div class="flex items-center gap-2 flex-wrap">
                <p class="font-semibold text-sghi-ink">{{ rdv.patient }}</p>
                <span 
                  :class="rdv.priorite >= 10 ? 'bg-red-100 text-red-700' : 'bg-yellow-100 text-yellow-700'"
                  class="text-xs px-2 py-0.5 rounded-full"
                >
                  Priorité {{ rdv.priorite }}
                </span>
              </div>
              <p class="text-xs text-sghi-muted mt-1 flex items-center gap-1">
                <span class="material-symbols-outlined text-sm">schedule</span>
                {{ formatDate(rdv.date_heure) }}
              </p>
              <p class="text-sm text-slate-600 mt-2">{{ rdv.motif || 'Motif non spécifié' }}</p>
              <p class="text-xs text-slate-400 mt-1 italic">📋 {{ rdv.raison_priorite }}</p>
            </div>
            <div class="flex gap-2 shrink-0">
              <button 
                @click="consulterPatient(rdv.patient_id, rdv.id)" 
                class="text-sm bg-sghi-teal text-white px-4 py-2 rounded-lg hover:bg-sghi-teal/80 transition flex items-center gap-1"
              >
                <span class="material-symbols-outlined text-sm">stethoscope</span>
                Consulter
              </button>
              <button 
                @click="voirDetails(rdv)" 
                class="text-sm border border-slate-300 px-3 py-2 rounded-lg hover:bg-slate-50 transition"
                title="Voir les détails"
              >
                <span class="material-symbols-outlined text-sm">visibility</span>
              </button>
            </div>
          </div>
        </div>
      </div>
      
      <div v-if="rendezVousPrioritaires.length > 5" class="mt-4 text-center">
        <router-link to="/medecin/agenda" class="text-sm text-sghi-teal hover:underline inline-flex items-center gap-1">
          Voir les {{ rendezVousPrioritaires.length - 5 }} autres rendez-vous
          <span class="material-symbols-outlined text-sm">arrow_forward</span>
        </router-link>
      </div>
      
      <div v-if="rendezVousPrioritaires.length === 0 && !loadingRdv" class="mt-4 text-center">
        <router-link to="/medecin/agenda" class="text-sm text-sghi-teal hover:underline inline-flex items-center gap-1">
          Voir l'agenda complet
          <span class="material-symbols-outlined text-sm">calendar_month</span>
        </router-link>
      </div>
    </div>

    <!-- Graphiques Médecin -->
    <RoleStatsCharts role="MEDECIN" :stats="stats" />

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

    <div class="sghi-card p-5 border-dashed">
      <h3 class="font-semibold text-sghi-ink">Aperçu du portail patient</h3>
      <p class="text-sm text-sghi-muted mt-1">
        Consultez le site tel que le voit un patient (sans pouvoir réserver ou commander à sa place).
      </p>
      <button type="button" class="sghi-btn-ghost mt-3" @click="openPreview">
        <span class="material-symbols-outlined text-lg">visibility</span>
        Ouvrir l'aperçu patient
      </button>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { getRendezVousPrioritaires, getMesStatistiques, formatApiError } from '../api'
import { notifyError } from '../utils/notify'
import { setStaffPatientPreview } from '../utils/auth'
import RoleStatsCharts from '../components/RoleStatsCharts.vue'

const router = useRouter()
const loadingRdv = ref(false)
const rendezVousPrioritaires = ref([])
const stats = ref({ mesPatients: 0, rdvAujourdhui: 0, prescriptions: 0, consultations: 0 })

const cards = [
  { to: '/medecin/agenda', icon: 'calendar_month', title: 'Mes rendez-vous', desc: 'RDV qui vous sont assignés.' },
  { to: '/medecin/messagerie', icon: 'chat', title: 'Messages patients', desc: 'Répondre aux questions reçues.' },
  { to: '/consultations', icon: 'stethoscope', title: 'Consultations', desc: 'Diagnostics et comptes-rendus.' },
  { to: '/prescriptions', icon: 'medication', title: 'Prescriptions', desc: 'Ordonnances électroniques.' },
  { to: '/patients', icon: 'groups', title: 'Dossiers patients', desc: 'Recherche et suivi des dossiers.' },
  { to: '/infirmerie', icon: 'monitor_heart', title: 'Infirmerie', desc: 'Plans de soins et constantes.' },
  { to: '/laboratory', icon: 'science', title: 'Laboratoire', desc: 'Demandes et résultats d\'examens.' },
  { to: '/hospitalisations', icon: 'local_hospital', title: 'Hospitalisations', desc: 'Admissions et sorties.' },
]

const formatDate = (dateStr) => {
  if (!dateStr) return 'Date non définie'
  const date = new Date(dateStr)
  return date.toLocaleDateString('fr-FR', {
    day: 'numeric',
    month: 'long',
    hour: '2-digit',
    minute: '2-digit'
  })
}

const consulterPatient = (patientId, rdvId) => {
  router.push(`/consultations?patient_id=${patientId}&rdv_id=${rdvId}`)
}

const voirDetails = (rdv) => {
  router.push(`/medecin/agenda?rdv_id=${rdv.id}`)
}

const openPreview = () => {
  setStaffPatientPreview(true)
  router.push('/accueil')
}

onMounted(async () => {
  // Charger les stats
  try {
    const data = await getMesStatistiques()
    stats.value = {
      mesPatients: data.nb_hospitalisations || 0,
      rdvAujourdhui: data.nb_rdv_ce_mois || 0,
      prescriptions: data.nb_prescriptions || 0,
      consultations: data.nb_consultations || 0
    }
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible de charger vos statistiques.'))
  }

  // Charger les RDV prioritaires
  loadingRdv.value = true
  try {
    const data = await getRendezVousPrioritaires()
    rendezVousPrioritaires.value = Array.isArray(data) ? data : []
  } catch (error) {
    notifyError(formatApiError(error, 'Impossible de charger les rendez-vous prioritaires.'))
    rendezVousPrioritaires.value = []
  } finally {
    loadingRdv.value = false
  }
})
</script>

<style scoped>
.sghi-card {
  background: white;
  border-radius: 1rem;
  border: 1px solid #e2e8f0;
  transition: all 0.2s ease;
}

.sghi-card-hover:hover {
  transform: translateY(-2px);
  box-shadow: 0 10px 25px -5px rgba(0, 0, 0, 0.1);
}

.sghi-page-title {
  font-size: 1.875rem;
  font-weight: 700;
  color: #0f172a;
}

.sghi-page-subtitle {
  font-size: 0.875rem;
  color: #64748b;
  margin-top: 0.25rem;
}

.sghi-teal {
  background-color: #0d9488;
}

.sghi-teal-soft {
  background-color: #ccfbf1;
}

.sghi-btn-ghost {
  display: inline-flex;
  align-items: center;
  gap: 0.5rem;
  padding: 0.5rem 1rem;
  border-radius: 0.5rem;
  font-size: 0.875rem;
  font-weight: 500;
  color: #0d9488;
  background-color: transparent;
  border: 1px solid #ccfbf1;
  transition: all 0.2s;
}

.sghi-btn-ghost:hover {
  background-color: #ccfbf1;
}
</style>