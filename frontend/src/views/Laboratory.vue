<template>
  <div class="sghi-page space-y-6">
    <h1 class="sghi-page-title">Laboratoire — Examens</h1>

    <!-- Onglets scrollables sur mobile -->
    <div class="border-b border-sghi-border overflow-x-auto">
      <div class="flex gap-1 min-w-max">
        <button
          @click="activeTab = 'examens'"
          :class="activeTab === 'examens' ? 'border-b-2 border-sghi-teal text-sghi-teal' : 'text-sghi-ink'"
          class="pb-2 px-3 sm:px-4 font-medium text-sm whitespace-nowrap transition-colors">
          Examens
        </button>
        <button
          @click="activeTab = 'types'"
          :class="activeTab === 'types' ? 'border-b-2 border-sghi-teal text-sghi-teal' : 'text-sghi-ink'"
          class="pb-2 px-3 sm:px-4 font-medium text-sm whitespace-nowrap transition-colors">
          Types d'examens
        </button>
        <button
          @click="activeTab = 'nouveau'"
          :class="activeTab === 'nouveau' ? 'border-b-2 border-sghi-teal text-sghi-teal' : 'text-sghi-ink'"
          class="pb-2 px-3 sm:px-4 font-medium text-sm whitespace-nowrap transition-colors">
          Nouvel examen
        </button>
        <button
          @click="activeTab = 'resultats'"
          :class="activeTab === 'resultats' ? 'border-b-2 border-sghi-teal text-sghi-teal' : 'text-sghi-ink'"
          class="pb-2 px-3 sm:px-4 font-medium text-sm whitespace-nowrap transition-colors">
          Saisie résultats
        </button>
      </div>
    </div>

    <!-- Liste des examens -->
    <div v-if="activeTab === 'examens'">
      <div class="sghi-card overflow-hidden">
        <div class="sghi-table-wrapper">
          <table class="min-w-full divide-y divide-sghi-border text-sm">
            <thead class="bg-sghi-sand/50 dark:bg-slate-800">
              <tr>
                <th class="px-4 py-3 text-left font-semibold text-sghi-ink">Patient</th>
                <th class="px-4 py-3 text-left font-semibold text-sghi-ink hide-sm">Type</th>
                <th class="px-4 py-3 text-left font-semibold text-sghi-ink">Statut</th>
                <th class="px-4 py-3 text-left font-semibold text-sghi-ink hide-xs">Date</th>
                <th class="px-4 py-3 text-left font-semibold text-sghi-ink">Actions</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-sghi-border">
              <tr v-for="examen in examens" :key="examen.id" class="hover:bg-sghi-sand/30 transition-colors">
                <td class="px-4 py-3">
                  <div>
                    <p class="font-medium text-sghi-ink truncate max-w-28 sm:max-w-none">{{ examen.patient }}</p>
                    <p class="text-xs text-sghi-muted sm:hidden">{{ examen.type_examen }}</p>
                  </div>
                </td>
                <td class="px-4 py-3 text-sghi-muted hide-sm">{{ examen.type_examen }}</td>
                <td class="px-4 py-3">
                  <span :class="getStatutClass(examen.statut)" class="px-2 py-0.5 text-xs rounded-full font-medium whitespace-nowrap">
                    {{ getStatutText(examen.statut) }}
                  </span>
                </td>
                <td class="px-4 py-3 text-sghi-muted hide-xs whitespace-nowrap">
                  {{ new Date(examen.date_prescription).toLocaleDateString('fr-FR') }}
                </td>
                <td class="px-4 py-3">
                  <div class="flex flex-wrap gap-1">
                    <button v-if="examen.statut === 'PRESCRIT'" @click="doPrelevement(examen.id)"
                      class="text-xs px-2 py-1 rounded bg-orange-50 text-orange-700 hover:bg-orange-100 whitespace-nowrap">
                      <span class="btn-label">Prélèvement</span>
                      <span class="material-symbols-outlined text-sm sm:hidden">colorize</span>
                    </button>
                    <button v-if="examen.statut === 'PRESCRIT' || examen.statut === 'EN_COURS'" @click="doAffectation(examen.id)"
                      class="text-xs px-2 py-1 rounded bg-blue-50 text-blue-700 hover:bg-blue-100 whitespace-nowrap">
                      <span class="btn-label">Affecter</span>
                      <span class="material-symbols-outlined text-sm sm:hidden">assignment_ind</span>
                    </button>
                    <button v-if="examen.statut === 'ANALYSE' || examen.statut === 'EN_COURS'" @click="doValiderBio(examen.id)"
                      class="text-xs px-2 py-1 rounded bg-purple-50 text-purple-700 hover:bg-purple-100 whitespace-nowrap">
                      <span class="btn-label">Valider</span>
                      <span class="material-symbols-outlined text-sm sm:hidden">verified</span>
                    </button>
                    <button v-if="examen.statut === 'VALIDE'" @click="doPublier(examen.id)"
                      class="text-xs px-2 py-1 rounded bg-green-50 text-green-700 hover:bg-green-100 whitespace-nowrap">
                      <span class="btn-label">Publier</span>
                      <span class="material-symbols-outlined text-sm sm:hidden">publish</span>
                    </button>
                    <button @click="downloadPdf(examen.id)"
                      class="text-xs px-2 py-1 rounded bg-red-50 text-red-700 hover:bg-red-100">
                      PDF
                    </button>
                  </div>
                </td>
              </tr>
              <tr v-if="!examens.length">
                <td colspan="5" class="px-4 py-10 text-center text-sghi-muted">Aucun examen</td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </div>

    <!-- Catalogue types d'examens -->
    <div v-if="activeTab === 'types'" class="space-y-6 max-w-3xl">
      <div class="sghi-card p-4 sm:p-6">
        <h2 class="font-semibold text-lg mb-1">Ajouter un type d'examen</h2>
        <p class="text-sm mb-4">Créez ici NFS, glycémie, urée, etc. — ils apparaîtront dans « Nouvel examen ».</p>
        <form class="grid sm:grid-cols-2 gap-4" @submit.prevent="submitNewType">
          <div>
            <label class="block text-sm font-medium mb-1">Nom</label>
            <input v-model="newType.nom" class="sghi-input" placeholder="Ex. Numération formule sanguine" required />
          </div>
          <div>
            <label class="block text-sm font-medium mb-1">Code</label>
            <input v-model="newType.code" class="sghi-input" placeholder="Ex. NFS" required maxlength="20" />
          </div>
          <div>
            <label class="block text-sm font-medium mb-1">Prix (FCFA)</label>
            <input v-model.number="newType.prix" type="number" min="0" step="1" class="sghi-input" required />
          </div>
          <div>
            <label class="block text-sm font-medium mb-1">Délai résultat (heures)</label>
            <input v-model.number="newType.delai_resultat_heures" type="number" min="1" class="sghi-input" />
          </div>
          <div class="sm:col-span-2">
            <button type="submit" class="sghi-btn-primary" :disabled="savingType">
              {{ savingType ? 'Enregistrement...' : 'Enregistrer le type' }}
            </button>
          </div>
        </form>
      </div>

      <div class="sghi-card overflow-hidden">
        <div class="p-4 border-b border-sghi-border font-semibold">Types enregistrés ({{ typesExamen.length }})</div>
        <div v-if="!typesExamen.length" class="p-8 text-center text-sm">
          Aucun type — ajoutez le premier ci-dessus ou via Django admin.
        </div>
        <table v-else class="min-w-full text-sm">
          <thead class="bg-sghi-sand/50">
            <tr>
              <th class="p-3 text-left">Code</th>
              <th class="p-3 text-left">Nom</th>
              <th class="p-3 text-left">Prix</th>
              <th class="p-3 text-left">Délai (h)</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="t in typesExamen" :key="t.id" class="border-t border-sghi-border">
              <td class="p-3 font-mono">{{ t.code }}</td>
              <td class="p-3">{{ t.nom }}</td>
              <td class="p-3">{{ t.prix?.toLocaleString?.('fr-FR') ?? t.prix }} FCFA</td>
              <td class="p-3">{{ t.delai_resultat_heures ?? 24 }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Nouvel examen -->
    <div v-if="activeTab === 'nouveau'" class="sghi-card p-4 sm:p-4 sm:p-6 max-w-2xl">
      <form @submit.prevent="createNewExamen" class="space-y-4">
        <div>
          <label class="block text-sm font-medium mb-1 text-sghi-ink">Patient</label>
          <select v-model="newExamen.patient_id" class="sghi-input" required>
            <option value="">Sélectionner un patient</option>
            <option v-for="patient in patients" :key="patient.id" :value="patient.id">
              {{ patient.nom }} {{ patient.prenom }}
            </option>
          </select>
        </div>
        
        <div class="mb-4">
          <label class="block text-sm font-medium mb-1">Type d'examen</label>
          <select v-model="newExamen.type_examen_id" class="sghi-input" required>
            <option value="">Sélectionner un type</option>
            <option v-for="type in typesExamen" :key="type.id" :value="type.id">
              {{ type.nom }} - {{ type.prix }} FCFA
            </option>
          </select>
          <button
            v-if="!typesExamen.length"
            type="button"
            class="mt-2 text-sm text-sghi-teal font-medium hover:underline"
            @click="activeTab = 'types'"
          >
            + Créer un type d'examen d'abord
          </button>
        </div>
        
        <div class="mb-4">
          <label class="block text-sm font-medium mb-1">Médecin prescripteur</label>
          <select v-model="newExamen.medecin_id" class="sghi-input" required>
            <option value="">Sélectionner un médecin</option>
            <option v-for="medecin in medecins" :key="medecin.id" :value="medecin.id">
              Dr. {{ medecin.nom }} {{ medecin.prenom }}
            </option>
          </select>
        </div>
        
        <div class="flex gap-3 mt-6">
          <button type="submit" class="bg-blue-600 text-white px-4 py-2 rounded-lg hover:bg-blue-700">
            Créer l'examen
          </button>
          <button type="button" @click="activeTab = 'examens'" class="border px-4 py-2 rounded-lg">
            Annuler
          </button>
        </div>
      </form>
    </div>

    <!-- Saisie résultats -->
    <div v-if="activeTab === 'resultats'" class="bg-white rounded-lg shadow p-6 max-w-2xl">
      <div class="mb-4">
        <label class="block text-sm font-medium mb-1">Examen</label>
        <select v-model="selectedExamenId" @change="loadExamenDetail" class="w-full border rounded-lg px-3 py-2">
          <option value="">Sélectionner un examen</option>
          <option v-for="examen in examensEnCours" :key="examen.id" :value="examen.id">
            {{ examen.patient }} - {{ examen.type_examen }}
          </option>
        </select>
      </div>
      
      <div v-if="selectedExamen">
        <div class="mb-4">
          <label class="block text-sm font-medium mb-1">Résultat</label>
          <textarea v-model="resultatData.resultat" rows="5" class="w-full border rounded-lg px-3 py-2" placeholder="Saisir le résultat de l'analyse..."></textarea>
        </div>
        
        <div class="mb-4">
          <label class="block text-sm font-medium mb-1">Commentaire (optionnel)</label>
          <textarea v-model="resultatData.commentaire" rows="2" class="w-full border rounded-lg px-3 py-2"></textarea>
        </div>
        
        <button @click="saveResultat" class="bg-green-600 text-white px-4 py-2 rounded-lg hover:bg-green-700">
          Valider et publier le résultat
        </button>
      </div>
    </div>

    <div v-if="resultModal" class="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4">
      <div class="bg-white rounded-xl p-6 max-w-lg w-full shadow-xl">
        <h3 class="font-semibold text-lg mb-2">Résultat examen #{{ resultModal.id }}</h3>
        <p class="text-sm text-gray-500 mb-4">{{ resultModal.patient }} — {{ resultModal.type_examen }}</p>
        <div v-if="resultModal.resultat" class="whitespace-pre-wrap border rounded-lg p-4 bg-gray-50">{{ resultModal.resultat }}</div>
        <p v-else class="text-gray-500 italic">Aucun résultat publié</p>
        <button @click="resultModal = null" class="mt-4 rounded-lg bg-slate-600 text-white px-4 py-2">Fermer</button>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, watch } from 'vue'
import { useRoute } from 'vue-router'
import { getExamens, createExamen, addResultat, getExamTypes, createExamType, addPrelevement, getResultat, affecterExamen, validerExamenBiologiste, publierExamen, getExamenPdfUrl, formatApiError } from '../api'
import { getPatients } from '../api'
import { getDoctors } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const route = useRoute()
const activeTab = ref('examens')
const examens = ref([])
const examensEnCours = ref([])
const patients = ref([])
const medecins = ref([])
const typesExamen = ref([])
const newType = ref({ nom: '', code: '', prix: 5000, delai_resultat_heures: 24 })
const savingType = ref(false)

const newExamen = ref({
  patient_id: '',
  type_examen_id: '',
  medecin_id: ''
})

const selectedExamenId = ref('')
const selectedExamen = ref(null)
const resultatData = ref({
  resultat: '',
  commentaire: ''
})
const resultModal = ref(null)

const getStatutClass = (statut) => {
  const classes = {
    'PRESCRIT': 'bg-yellow-100 text-yellow-800',
    'AFFECTE': 'bg-cyan-100 text-cyan-800',
    'EN_COURS': 'bg-blue-100 text-blue-800',
    'ANALYSE': 'bg-indigo-100 text-indigo-800',
    'VALIDE': 'bg-green-100 text-green-800',
    'PUBLIE': 'bg-purple-100 text-purple-800'
  }
  return classes[statut] || 'bg-gray-100 text-gray-800'
}

const getStatutText = (statut) => {
  const texts = {
    'PRESCRIT': 'Prescrit',
    'AFFECTE': 'Affecté',
    'EN_COURS': 'En cours',
    'ANALYSE': 'Analyse',
    'VALIDE': 'Validé',
    'PUBLIE': 'Publié'
  }
  return texts[statut] || statut
}

const loadExamens = async () => {
  try {
    const response = await getExamens(1, 100)
    const data = response?.items || []
    examens.value = data
    examensEnCours.value = data.filter(e => e.statut !== 'PUBLIE')
  } catch (error) {
    console.error('Erreur chargement examens', error)
  }
}

const loadPatients = async () => {
  try {
    const data = await getPatients()
    patients.value = data
  } catch (error) {
    console.error('Erreur chargement patients', error)
  }
}

const loadMedecins = async () => {
  try {
    const data = await getDoctors()
    medecins.value = data
  } catch (error) {
    console.error('Erreur chargement médecins', error)
  }
}

const createNewExamen = async () => {
  try {
    await createExamen({
      patient_id: Number(newExamen.value.patient_id),
      type_examen_id: Number(newExamen.value.type_examen_id),
      medecin_id: Number(newExamen.value.medecin_id),
      ordonnance_externe: false,
    })
    notifySuccess('Examen créé avec succès')
    activeTab.value = 'examens'
    loadExamens()
    newExamen.value = { patient_id: '', type_examen_id: '', medecin_id: '' }
  } catch (error) {
    console.error('Erreur création examen', error)
    notifyError(formatApiError(error, 'Erreur lors de la création de l\'examen.'))
  }
}

const loadExamenDetail = async () => {
  if (selectedExamenId.value) {
    selectedExamen.value = examens.value.find(e => e.id === parseInt(selectedExamenId.value))
    resultatData.value = { resultat: '', commentaire: '' }
  }
}

const saveResultat = async () => {
  if (!selectedExamenId.value) return
  
  try {
    await addResultat(selectedExamenId.value, resultatData.value)
    notifySuccess('Résultat enregistré et publié')
    activeTab.value = 'examens'
    loadExamens()
    selectedExamenId.value = ''
    selectedExamen.value = null
  } catch (error) {
    console.error('Erreur sauvegarde résultat', error)
    notifyError(formatApiError(error, 'Erreur lors de la sauvegarde du résultat.'))
  }
}

const doPrelevement = async (id) => {
  try {
    await addPrelevement(id)
    notifySuccess('Prélèvement enregistré')
    await loadExamens()
  } catch (e) {
    notifyError(formatApiError(e, 'Erreur prélèvement.'))
  }
}

const doAffectation = async (id) => {
  try {
    await affecterExamen(id)
    notifySuccess('Examen affecté au laborantin')
    await loadExamens()
  } catch (e) {
    notifyError(formatApiError(e, 'Erreur affectation.'))
  }
}

const doValiderBio = async (id) => {
  try {
    await validerExamenBiologiste(id)
    notifySuccess('Validé par le biologiste')
    await loadExamens()
  } catch (e) {
    notifyError(formatApiError(e, 'Erreur validation.'))
  }
}

const doPublier = async (id) => {
  try {
    await publierExamen(id)
    notifySuccess('Résultat publié au patient')
    await loadExamens()
  } catch (e) {
    notifyError(formatApiError(e, 'Erreur publication.'))
  }
}

const downloadPdf = (id) => window.open(getExamenPdfUrl(id), '_blank')

const voirResultat = async (id) => {
  const examen = examens.value.find(e => e.id === id)
  try {
    const res = await getResultat(id)
    resultModal.value = {
      id,
      patient: examen?.patient,
      type_examen: examen?.type_examen,
      resultat: res?.resultat || res?.commentaire || null,
    }
  } catch {
    resultModal.value = {
      id,
      patient: examen?.patient,
      type_examen: examen?.type_examen,
      resultat: null,
    }
  }
}

const loadTypes = async () => {
  try {
    typesExamen.value = await getExamTypes()
  } catch (error) {
    console.error('Erreur chargement types examens', error)
    typesExamen.value = []
  }
}

const submitNewType = async () => {
  savingType.value = true
  try {
    const code = newType.value.code.trim().toUpperCase()
    await createExamType({
      nom: newType.value.nom.trim(),
      code,
      prix: Number(newType.value.prix) || 0,
      delai_resultat_heures: Number(newType.value.delai_resultat_heures) || 24,
    })
    notifySuccess(`Type « ${code} » enregistré`)
    newType.value = { nom: '', code: '', prix: 5000, delai_resultat_heures: 24 }
    await loadTypes()
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible d\'enregistrer ce type.'))
  } finally {
    savingType.value = false
  }
}

const applyTabFromRoute = () => {
  const tab = route.query.tab
  if (tab === 'nouveau' || tab === 'resultats' || tab === 'examens' || tab === 'types') {
    activeTab.value = tab
  }
}

watch(() => route.query.tab, applyTabFromRoute)

onMounted(() => {
  applyTabFromRoute()
  loadExamens()
  loadPatients()
  loadMedecins()
  loadTypes()
})
</script>