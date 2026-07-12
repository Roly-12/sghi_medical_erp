<template>
  <div class="space-y-6">
    <div class="sghi-page-header">
      <div>
        <h2 class="sghi-title-responsive text-slate-900">Annuaire des médecins</h2>
        <p class="text-sm text-slate-500">Corps médical du CHU</p>
      </div>
      <div class="flex gap-3 flex-wrap">
        <div class="relative">
          <span class="absolute left-3 top-1/2 -translate-y-1/2 material-symbols-outlined text-slate-400 text-sm">search</span>
          <input 
            v-model="searchQuery" 
            type="text" 
            placeholder="Rechercher un médecin..." 
            class="border rounded-lg pl-9 pr-4 py-2 text-sm w-48 md:w-64 focus:outline-none focus:ring-2 focus:ring-indigo-500"
          />
        </div>
        <button 
          @click="showForm = !showForm" 
          class="bg-indigo-600 text-white px-4 py-2 rounded-lg text-sm hover:bg-indigo-700"
        >
          {{ showForm ? 'Fermer' : '+ Nouveau médecin' }}
        </button>
      </div>
    </div>

    <!-- Formulaire -->
    <div v-if="showForm" class="bg-white rounded-xl border border-slate-200 p-6">
      <h3 class="font-semibold mb-4">Ajouter un médecin</h3>
      <form @submit.prevent="createDoctor" class="grid grid-cols-2 gap-4">
        <input v-model="form.nom" placeholder="Nom *" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.prenom" placeholder="Prénom *" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.email" type="email" placeholder="Email *" class="border rounded-lg px-3 py-2" required />
        <PasswordInput v-model="form.password" input-class="border rounded-lg px-3 py-2" placeholder="Mot de passe *" required />
        <input v-model="form.specialite" placeholder="Spécialité *" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.telephone" placeholder="Téléphone *" class="border rounded-lg px-3 py-2" required />
        <div class="col-span-2">
          <label class="text-sm text-slate-500">Photo</label>
          <input type="file" ref="photoInput" accept="image/*" class="border rounded-lg px-3 py-2 w-full" @change="handlePhotoChange" />
          <div v-if="form.photoPreview" class="mt-2">
            <img :src="form.photoPreview" class="w-16 h-16 rounded-full object-cover" />
          </div>
        </div>
        <button type="submit" class="col-span-2 bg-green-600 text-white py-2 rounded-lg hover:bg-green-700">
          Créer le médecin
        </button>
      </form>
    </div>

    <!-- Liste des médecins -->
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
      <div 
        v-for="medecin in filteredMedecins" 
        :key="medecin.id" 
        class="bg-white rounded-xl border border-slate-200 p-6 shadow-sm hover:shadow-md transition"
      >
        <div class="flex items-center gap-4">
          <div class="w-16 h-16 rounded-full bg-slate-100 flex items-center justify-center overflow-hidden border-2 border-slate-200">
            <img 
              v-if="medecin.photo_url" 
              :src="medecin.photo_url" 
              :alt="medecin.nom" 
              class="w-full h-full object-cover"
              @error="medecin.photo_url = null"
            />
            <span v-else class="material-symbols-outlined text-3xl text-slate-400">person</span>
          </div>
          <div>
            <h3 class="font-semibold text-slate-900">Dr {{ medecin.nom }} {{ medecin.prenom }}</h3>
            <p class="text-sm text-slate-500">{{ medecin.specialite }}</p>
            <p class="text-xs text-slate-400">{{ medecin.email }}</p>
          </div>
        </div>
        <div class="mt-4 flex justify-between text-sm">
          <span class="text-slate-500">
            <span class="material-symbols-outlined text-sm align-middle">phone</span>
            {{ medecin.telephone }}
          </span>
          <span :class="medecin.est_actif ? 'text-green-600' : 'text-red-500'">
            {{ medecin.est_actif ? 'Actif' : 'Inactif' }}
          </span>
        </div>
        <div class="mt-3 flex gap-3 border-t pt-3">
          <button @click="openDetail(medecin)" class="text-indigo-600 text-sm hover:underline">Afficher</button>
          <button @click="openEdit(medecin)" class="text-blue-600 text-sm hover:underline">Modifier</button>
          <button @click="toggleActif(medecin)" class="text-amber-600 text-sm hover:underline">
            {{ medecin.est_actif ? 'Désactiver' : 'Activer' }}
          </button>
          <button @click="deleteMedecin(medecin.id)" class="text-red-600 text-sm hover:underline">Supprimer</button>
        </div>
      </div>
    </div>

    <div v-if="!filteredMedecins.length && !loading" class="text-center py-8 text-slate-500">
      Aucun médecin trouvé
    </div>
    <div v-if="loading" class="text-center py-8 text-slate-500">Chargement...</div>

    <!-- Modal Détails -->
    <div 
      v-if="detailModal.visible" 
      class="fixed inset-0 bg-black/50 backdrop-blur-sm flex items-center justify-center z-50 p-4"
      @click.self="closeDetail"
    >
      <div class="bg-white rounded-2xl shadow-2xl max-w-md w-full p-6 relative animate-fade-in">
        <button 
          @click="closeDetail" 
          class="absolute top-3 right-3 text-slate-400 hover:text-slate-600 transition p-1 rounded-full hover:bg-slate-100"
        >
          <span class="material-symbols-outlined">close</span>
        </button>
        
        <div class="flex flex-col items-center">
          <div class="w-32 h-32 rounded-full bg-slate-100 flex items-center justify-center overflow-hidden border-4 border-indigo-100">
            <img 
              v-if="detailModal.photo" 
              :src="detailModal.photo" 
              :alt="detailModal.nom" 
              class="w-full h-full object-cover"
            />
            <span v-else class="material-symbols-outlined text-6xl text-slate-400">person</span>
          </div>
          <h2 class="mt-4 text-2xl font-bold text-slate-900">Dr {{ detailModal.nom }} {{ detailModal.prenom }}</h2>
          <p class="text-indigo-600 font-medium">{{ detailModal.specialite }}</p>
        </div>

        <div class="mt-6 space-y-3 border-t pt-4">
          <div class="flex justify-between">
            <span class="text-slate-500">📧 Email</span>
            <span class="font-medium">{{ detailModal.email }}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-slate-500">📱 Téléphone</span>
            <span class="font-medium">{{ detailModal.telephone }}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-slate-500">🆔 N° Ordre</span>
            <span class="font-medium">{{ detailModal.numero_ordre || '—' }}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-slate-500">📊 Statut</span>
            <span :class="detailModal.est_actif ? 'text-green-600 font-semibold' : 'text-red-500 font-semibold'">
              {{ detailModal.est_actif ? 'Actif' : 'Inactif' }}
            </span>
          </div>
        </div>

        <div class="mt-6 flex gap-2 border-t pt-4 justify-end">
          <button 
            @click="toggleActif(detailModal)"
            :class="detailModal.est_actif ? 'bg-amber-100 text-amber-700 hover:bg-amber-200' : 'bg-green-100 text-green-700 hover:bg-green-200'"
            class="px-4 py-2 rounded-lg text-sm font-semibold transition"
          >
            {{ detailModal.est_actif ? 'Désactiver' : 'Activer' }}
          </button>
          <button 
            @click="closeDetail"
            class="px-4 py-2 rounded-lg text-sm font-semibold bg-indigo-600 text-white hover:bg-indigo-700 transition"
          >
            Fermer
          </button>
        </div>
      </div>
    </div>

    <!-- Modal Modifier -->
    <div 
      v-if="editModal.visible" 
      class="fixed inset-0 bg-black/50 backdrop-blur-sm flex items-center justify-center z-50 p-4"
      @click.self="closeEdit"
    >
      <div class="bg-white rounded-2xl shadow-2xl max-w-md w-full p-6 relative animate-fade-in">
        <button 
          @click="closeEdit" 
          class="absolute top-3 right-3 text-slate-400 hover:text-slate-600 transition p-1 rounded-full hover:bg-slate-100"
        >
          <span class="material-symbols-outlined">close</span>
        </button>
        
        <h2 class="text-xl font-bold text-slate-900 mb-4">Modifier le médecin</h2>
        
        <form @submit.prevent="submitEdit" class="space-y-4">
          <div>
            <label class="text-sm text-slate-500">Nom</label>
            <input v-model="editForm.nom" class="border rounded-lg px-3 py-2 w-full" required />
          </div>
          <div>
            <label class="text-sm text-slate-500">Prénom</label>
            <input v-model="editForm.prenom" class="border rounded-lg px-3 py-2 w-full" required />
          </div>
          <div>
            <label class="text-sm text-slate-500">Email</label>
            <input v-model="editForm.email" type="email" class="border rounded-lg px-3 py-2 w-full" required />
          </div>
          <div>
            <label class="text-sm text-slate-500">Spécialité</label>
            <input v-model="editForm.specialite" class="border rounded-lg px-3 py-2 w-full" required />
          </div>
          <div>
            <label class="text-sm text-slate-500">Téléphone</label>
            <input v-model="editForm.telephone" class="border rounded-lg px-3 py-2 w-full" required />
          </div>
          <div>
            <label class="text-sm text-slate-500">N° Ordre</label>
            <input v-model="editForm.numero_ordre" class="border rounded-lg px-3 py-2 w-full" />
          </div>
          <div>
            <label class="text-sm text-slate-500">Photo</label>
            <input type="file" accept="image/*" class="border rounded-lg px-3 py-2 w-full" @change="handleEditPhoto" />
            <div v-if="editForm.photoPreview" class="mt-2">
              <img :src="editForm.photoPreview" class="w-16 h-16 rounded-full object-cover" />
            </div>
          </div>
          <div class="flex items-center gap-4">
            <label class="text-sm text-slate-500 flex items-center gap-2">
              <input v-model="editForm.est_actif" type="checkbox" class="rounded" />
              Actif
            </label>
            <label class="text-sm text-slate-500 flex items-center gap-2">
              <input v-model="editForm.est_visible_portail" type="checkbox" class="rounded" />
              Visible sur le portail
            </label>
          </div>
          <div class="flex gap-2 justify-end pt-2">
            <button type="button" @click="closeEdit" class="px-4 py-2 border rounded-lg text-sm hover:bg-slate-50">Annuler</button>
            <button type="submit" class="px-4 py-2 bg-indigo-600 text-white rounded-lg text-sm hover:bg-indigo-700" :disabled="saving">
              {{ saving ? 'Enregistrement...' : 'Enregistrer' }}
            </button>
          </div>
        </form>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { getDoctors, updateDoctor, deleteDoctor, createDoctorAccount } from '../api'
import { notifySuccess, notifyError, confirmAction } from '../utils/notify'
import PasswordInput from '../components/PasswordInput.vue'

const medecins = ref([])
const searchQuery = ref('')
const showForm = ref(false)
const loading = ref(false)
const saving = ref(false)
const photoInput = ref(null)

const form = ref({
  nom: '',
  prenom: '',
  email: '',
  password: '',
  specialite: '',
  telephone: '',
  photo: null,
  photoPreview: null
})

const detailModal = ref({
  visible: false,
  id: null,
  nom: '',
  prenom: '',
  email: '',
  telephone: '',
  specialite: '',
  numero_ordre: '',
  photo: null,
  est_actif: true
})

const editModal = ref({
  visible: false,
  id: null
})

const editForm = ref({
  id: null,
  nom: '',
  prenom: '',
  email: '',
  telephone: '',
  specialite: '',
  numero_ordre: '',
  est_actif: true,
  est_visible_portail: true,
  photo: null,
  photoPreview: null
})

const filteredMedecins = computed(() => {
  if (!searchQuery.value) return medecins.value
  const q = searchQuery.value.toLowerCase()
  return medecins.value.filter(m => 
    m.nom?.toLowerCase().includes(q) || 
    m.prenom?.toLowerCase().includes(q) || 
    m.specialite?.toLowerCase().includes(q) ||
    m.email?.toLowerCase().includes(q)
  )
})

const handlePhotoChange = (e) => {
  const file = e.target.files[0]
  if (file) {
    form.value.photo = file
    form.value.photoPreview = URL.createObjectURL(file)
  }
}

const handleEditPhoto = (e) => {
  const file = e.target.files[0]
  if (file) {
    editForm.value.photo = file
    editForm.value.photoPreview = URL.createObjectURL(file)
  }
}

// ========== AFFICHER ==========
const openDetail = (medecin) => {
  detailModal.value = {
    visible: true,
    id: medecin.id,
    nom: medecin.nom || '',
    prenom: medecin.prenom || '',
    email: medecin.email || '',
    telephone: medecin.telephone || '',
    specialite: medecin.specialite || '',
    numero_ordre: medecin.numero_ordre || '',
    photo: medecin.photo_url || null,
    est_actif: medecin.est_actif !== undefined ? medecin.est_actif : true
  }
}

const closeDetail = () => {
  detailModal.value.visible = false
}

// ========== MODIFIER ==========
const openEdit = (medecin) => {
  editModal.value.visible = true
  editModal.value.id = medecin.id
  editForm.value = {
    id: medecin.id,
    nom: medecin.nom || '',
    prenom: medecin.prenom || '',
    email: medecin.email || '',
    telephone: medecin.telephone || '',
    specialite: medecin.specialite || '',
    numero_ordre: medecin.numero_ordre || '',
    est_actif: medecin.est_actif !== undefined ? medecin.est_actif : true,
    est_visible_portail: medecin.est_visible_portail !== undefined ? medecin.est_visible_portail : true,
    photo: null,
    photoPreview: null
  }
}

const closeEdit = () => {
  editModal.value.visible = false
  editModal.value.id = null
  editForm.value = { 
    id: null, nom: '', prenom: '', email: '', telephone: '', 
    specialite: '', numero_ordre: '', est_actif: true, 
    est_visible_portail: true, photo: null, photoPreview: null 
  }
}

// ✅ RENOMMÉ : submitEdit au lieu de updateDoctor (pour éviter conflit avec l'import)
const submitEdit = async () => {
  saving.value = true
  try {
    const payload = {
      nom: editForm.value.nom,
      prenom: editForm.value.prenom,
      email: editForm.value.email,
      telephone: editForm.value.telephone,
      specialite: editForm.value.specialite,
      numero_ordre: editForm.value.numero_ordre || '',
      est_actif: editForm.value.est_actif,
      est_visible_portail: editForm.value.est_visible_portail,
    }
    
    // Nettoyer les champs vides
    Object.keys(payload).forEach(key => {
      if (payload[key] === undefined || payload[key] === null) {
        delete payload[key]
      }
    })
    
    console.log('Payload envoyé:', payload)
    
    await updateDoctor(editForm.value.id, payload)
    notifySuccess('Médecin modifié avec succès')
    closeEdit()
    await loadDoctors()
  } catch (e) {
    console.error('Erreur modification:', e)
    notifyError(e.error || 'Erreur modification')
  } finally {
    saving.value = false
  }
}

// ========== CRÉER ==========
const createDoctor = async () => {
  try {
    const payload = { ...form.value }
    delete payload.photo
    delete payload.photoPreview
    
    const response = await createDoctorAccount(payload)
    if (response.success) {
      notifySuccess('Médecin créé avec succès')
      showForm.value = false
      form.value = { nom: '', prenom: '', email: '', password: '', specialite: '', telephone: '', photo: null, photoPreview: null }
      await loadDoctors()
    } else {
      notifyError(response.error || 'Erreur création')
    }
  } catch (e) {
    notifyError(e.error || 'Erreur création')
  }
}

// ========== ACTIVER/DÉSACTIVER ==========
const toggleActif = async (medecin) => {
  const newActif = !medecin.est_actif
  try {
    const payload = { est_actif: newActif }
    await updateDoctor(medecin.id, payload)
    notifySuccess(`Médecin ${newActif ? 'activé' : 'désactivé'} avec succès`)
    await loadDoctors()
    if (detailModal.value.visible && detailModal.value.id === medecin.id) {
      detailModal.value.est_actif = newActif
    }
  } catch (e) {
    notifyError(e.error || 'Erreur mise à jour')
  }
}

// ========== SUPPRIMER ==========
const deleteMedecin = async (id) => {
  const confirmed = await confirmAction({
    title: 'Supprimer le médecin',
    message: 'Êtes-vous sûr de vouloir supprimer définitivement ce médecin ? Cette action est irréversible.',
    confirmLabel: 'Supprimer',
    cancelLabel: 'Annuler',
    variant: 'danger',
  })
  
  if (!confirmed) return
  
  try {
    await deleteDoctor(id)
    notifySuccess('🗑️ Médecin supprimé avec succès')
    if (detailModal.value.visible && detailModal.value.id === id) {
      closeDetail()
    }
    if (editModal.value.visible && editModal.value.id === id) {
      closeEdit()
    }
    await loadDoctors()
  } catch (e) {
    notifyError('Erreur lors de la suppression')
  }
}

// ========== CHARGER ==========
const loadDoctors = async () => {
  loading.value = true
  try {
    const data = await getDoctors()
    medecins.value = data || []
  } catch (error) {
    console.error('Erreur chargement médecins:', error)
    medecins.value = []
  } finally {
    loading.value = false
  }
}

onMounted(loadDoctors)
</script>

<style scoped>
@keyframes fade-in {
  from { opacity: 0; transform: scale(0.95); }
  to { opacity: 1; transform: scale(1); }
}
.animate-fade-in {
  animation: fade-in 0.2s ease-out;
}
</style>