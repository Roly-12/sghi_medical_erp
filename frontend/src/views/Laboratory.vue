<template>
  <div class="p-6">
    <h1 class="text-2xl font-bold mb-6">Laboratoire - Examens</h1>
    
    <!-- Onglets -->
    <div class="border-b mb-6">
      <div class="flex gap-4">
        <button 
          @click="activeTab = 'examens'"
          :class="activeTab === 'examens' ? 'border-b-2 border-primary text-primary' : 'text-gray-500'"
          class="pb-2 px-4 font-medium">
          Examens
        </button>
        <button 
          @click="activeTab = 'nouveau'"
          :class="activeTab === 'nouveau' ? 'border-b-2 border-primary text-primary' : 'text-gray-500'"
          class="pb-2 px-4 font-medium">
          Nouvel examen
        </button>
        <button 
          @click="activeTab = 'resultats'"
          :class="activeTab === 'resultats' ? 'border-b-2 border-primary text-primary' : 'text-gray-500'"
          class="pb-2 px-4 font-medium">
          Saisie résultats
        </button>
      </div>
    </div>

    <!-- Liste des examens -->
    <div v-if="activeTab === 'examens'">
      <div class="bg-white rounded-lg shadow overflow-hidden">
        <table class="min-w-full divide-y divide-gray-200">
          <thead class="bg-gray-50">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Patient</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Type</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Statut</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Date</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Actions</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-gray-200">
            <tr v-for="examen in examens" :key="examen.id">
              <td class="px-6 py-4">{{ examen.patient }}</td>
              <td class="px-6 py-4">{{ examen.type_examen }}</td>
              <td class="px-6 py-4">
                <span :class="getStatutClass(examen.statut)" class="px-2 py-1 text-xs rounded-full">
                  {{ getStatutText(examen.statut) }}
                </span>
              </td>
              <td class="px-6 py-4">{{ new Date(examen.date_prescription).toLocaleDateString() }}</td>
              <td class="px-6 py-4 space-x-2">
                <button
                  v-if="examen.statut === 'PRESCRIT'"
                  @click="doPrelevement(examen.id)"
                  class="text-orange-600 hover:text-orange-800"
                >
                  Prélèvement
                </button>
                <button
                  v-if="examen.statut === 'PRESCRIT' || examen.statut === 'EN_COURS'"
                  @click="doAffectation(examen.id)"
                  class="text-blue-600 hover:text-blue-800"
                >
                  Affecter
                </button>
                <button
                  v-if="examen.statut === 'ANALYSE' || examen.statut === 'EN_COURS'"
                  @click="doValiderBio(examen.id)"
                  class="text-purple-600 hover:text-purple-800"
                >
                  Valider bio
                </button>
                <button
                  v-if="examen.statut === 'VALIDE'"
                  @click="doPublier(examen.id)"
                  class="text-green-600 hover:text-green-800"
                >
                  Publier
                </button>
                <button @click="voirResultat(examen.id)" class="text-blue-600 hover:text-blue-800">
                  Voir
                </button>
                <button @click="downloadPdf(examen.id)" class="text-red-600 hover:text-red-800">
                  PDF
                </button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Nouvel examen -->
    <div v-if="activeTab === 'nouveau'" class="bg-white rounded-lg shadow p-6 max-w-2xl">
      <form @submit.prevent="createNewExamen">
        <div class="mb-4">
          <label class="block text-sm font-medium mb-1">Patient</label>
          <select v-model="newExamen.patient_id" class="w-full border rounded-lg px-3 py-2" required>
            <option value="">Sélectionner un patient</option>
            <option v-for="patient in patients" :key="patient.id" :value="patient.id">
              {{ patient.nom }} {{ patient.prenom }}
            </option>
          </select>
        </div>
        
        <div class="mb-4">
          <label class="block text-sm font-medium mb-1">Type d'examen</label>
          <select v-model="newExamen.type_examen_id" class="w-full border rounded-lg px-3 py-2" required>
            <option value="">Sélectionner un type</option>
            <option v-for="type in typesExamen" :key="type.id" :value="type.id">
              {{ type.nom }} - {{ type.prix }} FCFA
            </option>
          </select>
        </div>
        
        <div class="mb-4">
          <label class="block text-sm font-medium mb-1">Médecin prescripteur</label>
          <select v-model="newExamen.medecin_id" class="w-full border rounded-lg px-3 py-2" required>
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
import { ref, onMounted } from 'vue'
import { getExamens, createExamen, addResultat, getExamTypes, addPrelevement, getResultat, affecterExamen, validerExamenBiologiste, publierExamen, getExamenPdfUrl } from '../api'
import { getPatients } from '../api'
import { getDoctors } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const activeTab = ref('examens')
const examens = ref([])
const examensEnCours = ref([])
const patients = ref([])
const medecins = ref([])
const typesExamen = ref([])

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
    const data = await getExamens()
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
    await createExamen(newExamen.value)
    notifySuccess('Examen créé avec succès')
    activeTab.value = 'examens'
    loadExamens()
    newExamen.value = { patient_id: '', type_examen_id: '', medecin_id: '' }
  } catch (error) {
    console.error('Erreur création examen', error)
    notifyError('Erreur lors de la création')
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
    notifyError('Erreur lors de la sauvegarde')
  }
}

const doPrelevement = async (id) => {
  try {
    await addPrelevement(id)
    notifySuccess('Prélèvement enregistré')
    await loadExamens()
  } catch (e) {
    notifyError(e.error || 'Erreur prélèvement')
  }
}

const doAffectation = async (id) => {
  try {
    await affecterExamen(id)
    notifySuccess('Examen affecté au laborantin')
    await loadExamens()
  } catch (e) {
    notifyError(e.error || 'Erreur affectation')
  }
}

const doValiderBio = async (id) => {
  try {
    await validerExamenBiologiste(id)
    notifySuccess('Validé par le biologiste')
    await loadExamens()
  } catch (e) {
    notifyError(e.error || 'Erreur validation')
  }
}

const doPublier = async (id) => {
  try {
    await publierExamen(id)
    notifySuccess('Résultat publié au patient')
    await loadExamens()
  } catch (e) {
    notifyError(e.error || 'Erreur publication')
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
  }
}

onMounted(() => {
  loadExamens()
  loadPatients()
  loadMedecins()
  loadTypes()
})
</script>