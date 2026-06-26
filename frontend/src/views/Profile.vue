<template>
  <div class="max-w-3xl mx-auto p-6">
    <h1 class="text-2xl font-bold mb-6 dark:text-white">Mon profil</h1>
    
    <div class="sghi-card p-6 space-y-6 dark:bg-slate-800 dark:border-gray-700">
      <!-- Photo de profil -->
      <div class="flex items-center gap-6">
        <div class="relative">
          <div class="w-24 h-24 rounded-full bg-sghi-teal-soft dark:bg-slate-700 flex items-center justify-center overflow-hidden">
            <img 
              v-if="photoUrl" 
              :src="photoUrl" 
              alt="Photo" 
              class="w-full h-full object-cover" 
            />
            <span v-else class="material-symbols-outlined text-4xl text-sghi-teal dark:text-gray-400">person</span>
          </div>
          <button 
            @click="triggerFileInput" 
            class="absolute bottom-0 right-0 bg-sghi-teal dark:bg-teal-600 text-white p-1 rounded-full hover:bg-sghi-teal/80 transition"
            title="Changer la photo"
          >
            <span class="material-symbols-outlined text-sm">edit</span>
          </button>
          <input 
            type="file" 
            ref="fileInput" 
            accept="image/*" 
            class="hidden" 
            @change="handlePhotoUpload" 
          />
        </div>
        <div>
          <p class="font-semibold text-lg dark:text-white">{{ user.nom || user.username }}</p>
          <p class="text-sm text-sghi-muted dark:text-gray-400">{{ user.email }}</p>
          <p class="text-xs text-sghi-teal dark:text-teal-400">{{ user.role }}</p>
        </div>
      </div>

      <!-- Barre de progression upload -->
      <div v-if="uploading" class="w-full">
        <div class="flex justify-between text-sm text-sghi-muted dark:text-gray-400 mb-1">
          <span>Téléchargement...</span>
          <span>{{ uploadProgress }}%</span>
        </div>
        <div class="w-full h-2 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
          <div 
            class="h-full bg-sghi-teal dark:bg-teal-500 transition-all duration-300 rounded-full"
            :style="{ width: uploadProgress + '%' }"
          ></div>
        </div>
      </div>

      <!-- Informations -->
      <form @submit.prevent="submitProfile" class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div>
          <label class="text-sm text-sghi-muted dark:text-gray-400">Nom</label>
          <input v-model="form.nom" class="sghi-input dark:bg-slate-700 dark:text-white dark:border-gray-600" required />
        </div>
        <div>
          <label class="text-sm text-sghi-muted dark:text-gray-400">Prénom</label>
          <input v-model="form.prenom" class="sghi-input dark:bg-slate-700 dark:text-white dark:border-gray-600" required />
        </div>
        <div>
          <label class="text-sm text-sghi-muted dark:text-gray-400">Email</label>
          <input v-model="form.email" type="email" class="sghi-input dark:bg-slate-700 dark:text-white dark:border-gray-600" required />
        </div>
        <div>
          <label class="text-sm text-sghi-muted dark:text-gray-400">Téléphone</label>
          <input v-model="form.telephone" class="sghi-input dark:bg-slate-700 dark:text-white dark:border-gray-600" />
        </div>
        <div class="md:col-span-2">
          <label class="text-sm text-sghi-muted dark:text-gray-400">Mot de passe</label>
          <input v-model="form.password" type="password" class="sghi-input dark:bg-slate-700 dark:text-white dark:border-gray-600" placeholder="Laisser vide pour ne pas changer" />
        </div>
        <button type="submit" class="md:col-span-2 sghi-btn-primary" :disabled="submitting">
          {{ submitting ? 'Enregistrement...' : 'Enregistrer' }}
        </button>
      </form>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, computed } from 'vue'
import { getMe, updateProfile as updateProfileApi, uploadPhoto } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'

const user = ref({})
const form = ref({ nom: '', prenom: '', email: '', telephone: '', password: '' })
const fileInput = ref(null)
const uploading = ref(false)
const uploadProgress = ref(0)
const submitting = ref(false)
const photoUrl = ref(null)

const triggerFileInput = () => fileInput.value?.click()

const handlePhotoUpload = async (e) => {
  const file = e.target.files?.[0]
  if (!file) return
  
  // Vérifier le type
  if (!file.type.startsWith('image/')) {
    notifyError('Veuillez sélectionner une image')
    return
  }
  
  // Vérifier la taille (5MB max)
  if (file.size > 5 * 1024 * 1024) {
    notifyError('L\'image ne doit pas dépasser 5MB')
    return
  }
  
  uploading.value = true
  uploadProgress.value = 0
  
  try {
    const fd = new FormData()
    fd.append('photo', file)
    
    // Simuler la progression
    const interval = setInterval(() => {
      if (uploadProgress.value < 90) {
        uploadProgress.value += 10
      }
    }, 200)
    
    const response = await uploadPhoto(fd)
    
    clearInterval(interval)
    uploadProgress.value = 100
    
    if (response.success) {
      photoUrl.value = response.photo_url || URL.createObjectURL(file)
      notifySuccess('Photo de profil mise à jour')
      await loadProfile()
    } else {
      notifyError(response.error || 'Erreur upload photo')
    }
  } catch (error) {
    notifyError(error.error || 'Erreur lors du téléchargement')
  } finally {
    uploading.value = false
    uploadProgress.value = 0
    // Réinitialiser l'input file
    if (fileInput.value) fileInput.value.value = ''
  }
}

const loadProfile = async () => {
  try {
    const data = await getMe()
    user.value = data
    photoUrl.value = data.photo || null
    form.value = {
      nom: data.nom || data.last_name || '',
      prenom: data.prenom || data.first_name || '',
      email: data.email || '',
      telephone: data.telephone || '',
      password: ''
    }
  } catch (e) {
    notifyError('Erreur chargement profil')
  }
}

const submitProfile = async () => {
  submitting.value = true
  try {
    await updateProfileApi(form.value)
    notifySuccess('Profil mis à jour')
    await loadProfile()
  } catch (e) {
    notifyError(e?.error || 'Erreur mise à jour')
  } finally {
    submitting.value = false
  }
}

onMounted(loadProfile)
</script>