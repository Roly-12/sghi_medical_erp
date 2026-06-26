<template>
  <section class="w-full space-y-6">
    <PageHero title="Prendre un rendez-vous" subtitle="Choisissez un médecin et un créneau — connexion requise uniquement à la confirmation." />

    <div class="flex justify-center gap-2">
      <span v-for="(label, i) in steps" :key="i" class="flex items-center gap-2 text-sm">
        <span class="w-7 h-7 rounded-full flex items-center justify-center font-semibold text-xs"
          :class="step >= i ? 'bg-sghi-teal text-white' : 'bg-sghi-sand text-sghi-muted'">{{ i + 1 }}</span>
        <span :class="step >= i ? 'text-sghi-teal font-medium' : 'text-sghi-muted'" class="hidden sm:inline">{{ label }}</span>
        <span v-if="i < 2" class="w-8 h-px bg-slate-200 hidden sm:block"></span>
      </span>
    </div>

    <div
      v-if="staffPreview"
      class="rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900"
    >
      Réservation désactivée en mode aperçu personnel.
    </div>

    <form class="sghi-card p-6 md:p-8 space-y-5" @submit.prevent="submit">
      <div v-show="step >= 0">
        <label class="text-sm font-semibold text-slate-700">Médecin</label>
        <select v-model="form.medecin_id" required class="w-full mt-1.5 border border-slate-200 rounded-xl px-4 py-3 focus:ring-2 focus:ring-indigo-500" @change="onMedecinChange">
          <option value="">Choisir un praticien</option>
          <option v-for="m in doctors" :key="m.id" :value="m.id">
            Dr {{ m.nom }} {{ m.prenom }} — {{ m.specialite }}
          </option>
        </select>
      </div>

      <div v-show="step >= 1 && form.medecin_id">
        <label class="text-sm font-semibold text-slate-700">Date</label>
        <input v-model="form.date" type="date" required :min="today" class="w-full mt-1.5 border border-slate-200 rounded-xl px-4 py-3" @change="loadCreneaux" />
      </div>

      <div v-show="step >= 1 && creneaux.length">
        <label class="text-sm font-semibold text-slate-700">Créneau disponible</label>
        <div class="mt-2 grid grid-cols-3 sm:grid-cols-4 gap-2">
          <button
            v-for="c in creneaux"
            :key="c"
            type="button"
            @click="form.date_heure = c; step = 2"
            :class="form.date_heure === c ? 'bg-indigo-600 text-white border-indigo-600' : 'bg-slate-50 border-slate-200 hover:border-indigo-300'"
            class="py-2 rounded-xl text-sm font-medium border transition"
          >{{ formatSlot(c) }}</button>
        </div>
      </div>

      <div v-show="step >= 1 && form.medecin_id && form.date && !creneaux.length">
        <label class="text-sm font-semibold text-slate-700">Heure souhaitée</label>
        <input v-model="manualTime" type="time" class="w-full mt-1.5 border border-slate-200 rounded-xl px-4 py-3" />
      </div>

      <div v-show="step >= 2 || manualTime">
        <label class="text-sm font-semibold text-slate-700">Motif de consultation</label>
        <textarea v-model="form.motif" rows="3" class="w-full mt-1.5 border border-slate-200 rounded-xl px-4 py-3" placeholder="Décrivez brièvement le motif de votre visite..." required />
      </div>

      <button
        type="submit"
        :disabled="staffPreview"
        class="w-full bg-indigo-600 text-white py-3 rounded-xl font-semibold hover:bg-indigo-700 transition flex items-center justify-center gap-2 disabled:opacity-50 disabled:cursor-not-allowed"
      >
        <span class="material-symbols-outlined">check_circle</span>
        Confirmer le rendez-vous
      </button>
    </form>

    <div v-if="mesRdvs.length" class="bg-white border rounded-2xl p-6 shadow-sm">
      <h3 class="font-semibold text-lg mb-4">Mes rendez-vous</h3>
      <div v-for="r in mesRdvs" :key="r.id" class="flex items-center gap-4 py-3 border-t first:border-0">
        <div class="w-10 h-10 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center shrink-0">
          <span class="material-symbols-outlined">event</span>
        </div>
        <div class="flex-1">
          <p class="font-medium">{{ r.medecin }}</p>
          <p class="text-sm text-slate-500">{{ new Date(r.date_heure).toLocaleString('fr-FR') }}</p>
        </div>
        <span :class="statutBadge(r.statut)" class="text-xs px-2.5 py-1 rounded-full font-bold uppercase">{{ statutLabel(r.statut) }}</span>
      </div>
    </div>

    <AuthPromptModal :show="showAuthModal" action="confirmer votre rendez-vous" @close="showAuthModal = false" />
  </section>
</template>
<script setup>
import { ref, computed, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { getPublicDoctors, createRendezVous, getMesRendezVous, getMedecinCreneaux } from '../../api'
import { notifySuccess, notifyError, notifyWarning } from '../../utils/notify'
import { isAuthenticated, isStaffPatientPreview } from '../../utils/auth'

const staffPreview = computed(() => isStaffPatientPreview())
import AuthPromptModal from '../../components/AuthPromptModal.vue'
import PageHero from '../../components/PageHero.vue'

const route = useRoute()
const router = useRouter()
const showAuthModal = ref(false)
const steps = ['Médecin', 'Date & heure', 'Confirmation']
const step = ref(0)
const doctors = ref([])
const mesRdvs = ref([])
const creneaux = ref([])
const manualTime = ref('')
const today = new Date().toISOString().slice(0, 10)
const form = ref({
  medecin_id: route.query.medecin_id || '',
  date: today,
  date_heure: '',
  motif: '',
})

const formatSlot = (iso) => new Date(iso).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' })

const statutLabel = (s) => ({ DEMANDE: 'En attente', CONFIRME: 'Confirmé', ANNULE: 'Annulé', TERMINE: 'Terminé' }[s] || s)
const statutBadge = (s) => ({
  DEMANDE: 'bg-amber-100 text-amber-800',
  CONFIRME: 'bg-green-100 text-green-800',
  ANNULE: 'bg-red-100 text-red-800',
  TERMINE: 'bg-slate-100 text-slate-600',
}[s] || 'bg-slate-100')

const onMedecinChange = () => { step.value = 1; loadCreneaux() }

const loadCreneaux = async () => {
  form.value.date_heure = ''
  if (!form.value.medecin_id || !form.value.date) { creneaux.value = []; return }
  try {
    const res = await getMedecinCreneaux(Number(form.value.medecin_id), form.value.date)
    creneaux.value = res.creneaux || res.slots || []
    step.value = 1
  } catch { creneaux.value = [] }
}

const load = async () => {
  doctors.value = await getPublicDoctors()
  if (isAuthenticated()) {
    try { mesRdvs.value = await getMesRendezVous() } catch { mesRdvs.value = [] }
  }
  if (form.value.medecin_id) { step.value = 1; await loadCreneaux() }
}

const submit = async () => {
  if (staffPreview.value) return
  if (!isAuthenticated()) {
    showAuthModal.value = true
    return
  }
  let dateHeure = form.value.date_heure
  if (!dateHeure && manualTime.value) {
    dateHeure = new Date(`${form.value.date}T${manualTime.value}`).toISOString()
  }
  if (!dateHeure) { notifyWarning('Choisissez un créneau ou une heure'); return }
  try {
    await createRendezVous({
      medecin_id: Number(form.value.medecin_id),
      date_heure: dateHeure,
      motif: form.value.motif,
    })
    notifySuccess('Demande de rendez-vous envoyée — vous recevrez une confirmation par email')
    form.value.motif = ''; form.value.date_heure = ''; manualTime.value = ''; step.value = 0
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur lors de la réservation')
  }
}

onMounted(load)
</script>
