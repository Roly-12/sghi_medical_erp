<template>
  <div class="space-y-6">
    <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
      <div>
        <h2 class="sghi-title-responsive text-slate-900">{{ title }}</h2>
        <p class="text-sm text-slate-500">{{ subtitle }}</p>
      </div>
      <select v-model="filterStatut" class="border rounded-xl px-4 py-2 text-sm">
        <option value="">Tous les statuts</option>
        <option value="DEMANDE">En attente</option>
        <option value="CONFIRME">Confirmés</option>
        <option value="ANNULE">Annulés</option>
        <option value="TERMINE">Terminés</option>
      </select>
    </div>

    <div v-if="loading" class="text-center py-12 text-slate-400">Chargement...</div>
    <div v-else class="space-y-4">
      <article
        v-for="r in filtered"
        :key="r.id"
        class="bg-white rounded-2xl border border-slate-100 shadow-sm p-5 hover:shadow-md transition"
      >
        <div class="flex flex-col lg:flex-row lg:items-center gap-4 justify-between">
          <div class="flex items-start gap-4">
            <div class="w-12 h-12 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center shrink-0">
              <span class="material-symbols-outlined">event</span>
            </div>
            <div>
              <p class="font-semibold text-lg">{{ formatDate(r.date_heure) }}</p>
              <p class="text-slate-700">{{ r.patient }}</p>
              <p class="text-sm text-slate-500">{{ r.medecin }} — {{ r.specialite }}</p>
              <p v-if="r.motif" class="text-xs text-slate-400 mt-1">{{ r.motif }}</p>
            </div>
          </div>
          <span :class="badgeClass(r.statut)" class="self-start px-3 py-1 rounded-full text-xs font-bold uppercase">
            {{ statutLabel(r.statut) }}
          </span>
        </div>

        <div v-if="r.statut !== 'ANNULE' && r.statut !== 'TERMINE'" class="mt-4 flex flex-wrap gap-2 border-t pt-4">
          <button
            v-if="r.statut !== 'CONFIRME'"
            @click="action(r.id, 'confirmer')"
            :disabled="busyId === r.id"
            class="inline-flex items-center gap-1 px-3 py-2 rounded-xl bg-green-600 text-white text-sm font-semibold disabled:opacity-50"
          >
            <span class="material-symbols-outlined text-base">check_circle</span> Confirmer
          </button>
          <button
            v-if="r.statut !== 'DEMANDE'"
            @click="action(r.id, 'attente')"
            :disabled="busyId === r.id"
            class="inline-flex items-center gap-1 px-3 py-2 rounded-xl bg-amber-50 text-amber-800 border border-amber-200 text-sm font-semibold"
          >
            <span class="material-symbols-outlined text-base">hourglass_top</span> En attente
          </button>
          <button
            @click="openDecale(r)"
            :disabled="busyId === r.id"
            class="inline-flex items-center gap-1 px-3 py-2 rounded-xl bg-sky-50 text-sky-800 border border-sky-200 text-sm font-semibold"
          >
            <span class="material-symbols-outlined text-base">schedule</span> Décaler
          </button>
          <button
            v-if="r.statut === 'CONFIRME'"
            @click="action(r.id, 'terminer')"
            :disabled="busyId === r.id"
            class="inline-flex items-center gap-1 px-3 py-2 rounded-xl bg-slate-100 text-slate-700 text-sm font-semibold"
          >
            <span class="material-symbols-outlined text-base">task_alt</span> Terminé
          </button>
          <button
            @click="action(r.id, 'annuler')"
            :disabled="busyId === r.id"
            class="inline-flex items-center gap-1 px-3 py-2 rounded-xl bg-red-50 text-red-700 border border-red-200 text-sm font-semibold"
          >
            <span class="material-symbols-outlined text-base">cancel</span> Annuler
          </button>
        </div>
      </article>
      <p v-if="!filtered.length" class="text-center py-12 text-slate-400">Aucun rendez-vous</p>
    </div>

    <!-- Modal décaler -->
    <div v-if="decaleModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4" @click.self="decaleModal = null">
      <div class="bg-white rounded-2xl p-6 w-full max-w-md shadow-xl">
        <h3 class="font-semibold text-lg mb-4">Reporter le rendez-vous</h3>
        <p class="text-sm text-slate-500 mb-3">{{ decaleModal.patient }} — {{ decaleModal.medecin }}</p>
        <input v-model="nouvelleDate" type="datetime-local" class="w-full border rounded-xl px-4 py-3 mb-4"/>
        <p class="text-xs text-slate-400 mb-4">Un email sera envoyé au patient avec la nouvelle date.</p>
        <div class="flex flex-wrap gap-2 justify-end">
          <button @click="decaleModal = null" class="px-4 py-2 border rounded-xl">Annuler</button>
          <button @click="submitDecale" :disabled="busyId" class="px-4 py-2 bg-indigo-600 text-white rounded-xl font-semibold">Confirmer</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'

defineProps({
  title: { type: String, default: 'Agenda des rendez-vous' },
  subtitle: {
    type: String,
    default: 'Confirmer, reporter ou annuler — le patient reçoit un email à chaque action',
  },
  mineOnly: { type: Boolean, default: false },
})
import {
  getAgendaRendezVous, confirmerRdv, annulerRdv, mettreEnAttenteRdv,
  terminerRdv, decalerRdv,
} from '../api'
import { notifySuccess, notifyError, confirmAction } from '../utils/notify'
import { useEventStream } from '../composables/useEventStream'

const rdvs = ref([])
const loading = ref(true)
const busyId = ref(null)
const filterStatut = ref('')
const decaleModal = ref(null)
const nouvelleDate = ref('')

const filtered = computed(() =>
  filterStatut.value ? rdvs.value.filter(r => r.statut === filterStatut.value) : rdvs.value
)

const statutLabel = (s) => ({
  DEMANDE: 'En attente', CONFIRME: 'Confirmé', ANNULE: 'Annulé', TERMINE: 'Terminé',
}[s] || s)

const badgeClass = (s) => ({
  DEMANDE: 'bg-amber-100 text-amber-800',
  CONFIRME: 'bg-green-100 text-green-800',
  ANNULE: 'bg-red-100 text-red-800',
  TERMINE: 'bg-slate-100 text-slate-600',
}[s] || 'bg-slate-100')

const formatDate = (d) => d ? new Date(d).toLocaleString('fr-FR', { dateStyle: 'medium', timeStyle: 'short' }) : '—'

const load = async () => {
  loading.value = true
  try { rdvs.value = await getAgendaRendezVous() } catch { rdvs.value = [] }
  loading.value = false
}

const actionMap = {
  confirmer: confirmerRdv,
  annuler: annulerRdv,
  attente: mettreEnAttenteRdv,
  terminer: terminerRdv,
}

const action = async (id, name) => {
  if (name === 'annuler' && !await confirmAction(
    'Le patient sera notifié par email.',
    { title: 'Annuler ce rendez-vous ?', confirmLabel: 'Oui, annuler', variant: 'danger' },
  )) return
  busyId.value = id
  try {
    const fn = actionMap[name]
    const res = await fn(id)
    if (res.success) {
      notifySuccess('Rendez-vous mis à jour — email envoyé au patient')
      await load()
    } else notifyError(res.error || 'Erreur')
  } catch (e) {
    notifyError(e.error || 'Erreur')
  } finally {
    busyId.value = null
  }
}

const openDecale = (r) => {
  decaleModal.value = r
  const d = new Date(r.date_heure)
  nouvelleDate.value = d.toISOString().slice(0, 16)
}

const submitDecale = async () => {
  if (!decaleModal.value || !nouvelleDate.value) return
  busyId.value = decaleModal.value.id
  try {
    const res = await decalerRdv(decaleModal.value.id, new Date(nouvelleDate.value).toISOString())
    if (res.success) {
      decaleModal.value = null
      notifySuccess('Rendez-vous reporté — patient notifié par email')
      await load()
    } else notifyError(res.error || 'Erreur')
  } catch (e) {
    notifyError(e.error || 'Erreur')
  } finally {
    busyId.value = null
  }
}

onMounted(load)

// Temps réel : un nouveau RDV ou un changement de statut (fait par le patient,
// par exemple) met à jour la liste sans que le personnel ait à recharger la
// page. On évite de rafraîchir pendant qu'une action manuelle est en cours,
// pour ne pas créer de scintillement de la liste sous la souris de l'utilisateur.
useEventStream({
  onRdv: () => { if (!busyId.value) load() },
})
</script>
