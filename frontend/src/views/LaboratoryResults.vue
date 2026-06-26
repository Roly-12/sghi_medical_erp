 <template>
  <div class="p-6">
    <div class="mb-6">
      <h1 class="text-3xl font-bold text-gray-800">Mes résultats d'analyses</h1>
      <p class="text-gray-500 mt-1">Consultez vos résultats de laboratoire</p>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Liste des examens -->
      <div class="lg:col-span-1">
        <div class="bg-white rounded-xl shadow-sm overflow-hidden">
          <div class="p-4 border-b bg-gray-50">
            <h2 class="font-semibold">Examens disponibles</h2>
          </div>
          <div class="divide-y">
            <div 
              v-for="examen in examens" 
              :key="examen.id"
              @click="selectExamen(examen)"
              :class="['p-4 cursor-pointer hover:bg-gray-50 transition', selectedExamen?.id === examen.id ? 'bg-indigo-50 border-l-4 border-indigo-600' : '']"
            >
              <p class="font-medium">{{ examen.type_examen_nom }}</p>
              <p class="text-xs text-gray-500">{{ formatDate(examen.date_prescription) }}</p>
              <span :class="getStatusClass(examen.statut)" class="inline-block px-2 py-0.5 rounded-full text-xs mt-1">
                {{ getStatusText(examen.statut) }}
              </span>
            </div>
            <div v-if="examens.length === 0" class="p-8 text-center text-gray-500">
              Aucun examen trouvé
            </div>
          </div>
        </div>
      </div>

      <!-- Détails du résultat -->
      <div class="lg:col-span-2">
        <div v-if="selectedExamen" class="bg-white rounded-xl shadow-sm overflow-hidden">
          <div class="p-6 border-b bg-gray-50">
            <div class="flex justify-between items-start">
              <div>
                <h2 class="text-xl font-bold">{{ selectedExamen.type_examen_nom }}</h2>
                <p class="text-sm text-gray-500">Prescrit le {{ formatDate(selectedExamen.date_prescription) }}</p>
              </div>
              <span :class="getStatusClass(selectedExamen.statut)" class="px-3 py-1 rounded-full text-sm font-medium">
                {{ getStatusText(selectedExamen.statut) }}
              </span>
            </div>
          </div>

          <div class="p-6" v-if="selectedExamen.resultat">
            <div class="mb-6">
              <h3 class="font-semibold text-gray-700 mb-2">Résultat</h3>
              <div class="bg-gray-50 rounded-lg p-4">
                <p class="whitespace-pre-wrap">{{ selectedExamen.resultat.resultat }}</p>
              </div>
            </div>

            <div v-if="selectedExamen.resultat.commentaire" class="mb-6">
              <h3 class="font-semibold text-gray-700 mb-2">Commentaire du biologiste</h3>
              <div class="bg-blue-50 rounded-lg p-4">
                <p class="text-blue-800">{{ selectedExamen.resultat.commentaire }}</p>
              </div>
            </div>

            <div class="text-sm text-gray-500">
              Validé par Dr {{ selectedExamen.resultat.valide_par }} le {{ formatDate(selectedExamen.resultat.date_validation) }}
            </div>

            <div class="mt-6 flex gap-3">
              <button @click="downloadPDF(selectedExamen)" class="flex items-center gap-2 px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700">
                <span class="material-symbols-outlined text-sm">picture_as_pdf</span>
                Télécharger PDF
              </button>
              <button @click="shareResult" class="flex items-center gap-2 px-4 py-2 border rounded-lg hover:bg-gray-50">
                <span class="material-symbols-outlined text-sm">share</span>
                Partager
              </button>
            </div>
          </div>

          <div v-else class="p-12 text-center text-gray-500">
            <span class="material-symbols-outlined text-5xl mb-3">science</span>
            <p>Résultats en cours d'analyse</p>
            <p class="text-sm mt-1">Vous serez notifié par email dès disponibilité</p>
          </div>
        </div>

        <div v-else class="bg-white rounded-xl shadow-sm p-12 text-center text-gray-500">
          <span class="material-symbols-outlined text-5xl mb-3">folder_open</span>
          <p>Sélectionnez un examen pour voir les détails</p>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getExamens } from '../api'
import { notifyInfo } from '../utils/notify'

const examens = ref([])
const selectedExamen = ref(null)

const getStatusClass = (statut) => {
  const classes = {
    'PRESCRIT': 'bg-yellow-100 text-yellow-800',
    'EN_COURS': 'bg-blue-100 text-blue-800',
    'ANALYSE': 'bg-purple-100 text-purple-800',
    'VALIDE': 'bg-green-100 text-green-800',
    'PUBLIE': 'bg-gray-100 text-gray-800'
  }
  return classes[statut] || 'bg-gray-100 text-gray-800'
}

const getStatusText = (statut) => {
  const texts = {
    'PRESCRIT': 'Prescrit',
    'EN_COURS': 'Prélèvement effectué',
    'ANALYSE': 'En analyse',
    'VALIDE': 'Validé',
    'PUBLIE': 'Publié'
  }
  return texts[statut] || statut
}

const formatDate = (date) => new Date(date).toLocaleDateString('fr-FR')

const selectExamen = (examen) => {
  selectedExamen.value = examen
}

const downloadPDF = (examen) => {
  window.open(`/api/v1/laboratoire/examens/${examen.id}/pdf`, '_blank')
}

const shareResult = () => {
  if (navigator.share) {
    navigator.share({
      title: 'Résultat d\'analyse médicale',
      text: `Résultat ${selectedExamen.value.type_examen_nom}`,
      url: window.location.href
    })
  } else {
    navigator.clipboard.writeText(window.location.href)
    notifyInfo('Lien copié dans le presse-papier')
  }
}

onMounted(async () => {
  try {
    const data = await getExamens()
    examens.value = data.filter(e => e.statut === 'PUBLIE' || e.statut === 'VALIDE')
  } catch (error) {
    console.error('Erreur chargement:', error)
  }
})
</script>