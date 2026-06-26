<template>
  <div class="min-h-screen flex items-center justify-center bg-gradient-to-br from-blue-50 to-indigo-100">
    <div class="bg-white p-8 rounded-2xl shadow-xl w-full max-w-md">
      <h1 class="text-2xl font-bold text-center mb-2">Créer un compte patient</h1>
      <p class="text-center text-gray-500 text-sm mb-6">Accédez à vos résultats et factures</p>

      <div v-if="error" class="bg-red-50 text-red-700 p-3 rounded-xl mb-4 text-sm">{{ error }}</div>
      <div v-if="success" class="bg-green-50 text-green-700 p-3 rounded-xl mb-4 text-sm">{{ success }}</div>

      <form @submit.prevent="submit" class="space-y-3">
        <input v-model="form.nom" placeholder="Nom" class="w-full border rounded-xl px-4 py-2" required />
        <input v-model="form.prenom" placeholder="Prénom" class="w-full border rounded-xl px-4 py-2" required />
        <input v-model="form.telephone" placeholder="Téléphone" class="w-full border rounded-xl px-4 py-2" required />
        <input v-model="form.email" type="email" placeholder="Email (identifiant unique)" class="w-full border rounded-xl px-4 py-2" required />
        <input v-model="form.password" type="password" placeholder="Mot de passe (8 car. min.)" class="w-full border rounded-xl px-4 py-2" required minlength="8" />
        <input v-model="form.password2" type="password" placeholder="Confirmer mot de passe" class="w-full border rounded-xl px-4 py-2" required />
        <button type="submit" :disabled="loading" class="w-full bg-indigo-600 text-white py-2 rounded-xl font-semibold disabled:opacity-50">
          {{ loading ? 'Création...' : 'Créer mon compte' }}
        </button>
      </form>
      <p class="text-center text-sm mt-4 text-gray-500">
        Déjà inscrit ?
        <router-link to="/login" class="text-indigo-600">Se connecter</router-link>
      </p>
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { registerPatient } from '../api'

const router = useRouter()
const loading = ref(false)
const error = ref('')
const success = ref('')
const form = ref({ nom: '', prenom: '', telephone: '', email: '', password: '', password2: '' })

const submit = async () => {
  error.value = ''
  success.value = ''
  if (form.value.password !== form.value.password2) {
    error.value = 'Les mots de passe ne correspondent pas'
    return
  }
  loading.value = true
  try {
    const res = await registerPatient({
      nom: form.value.nom,
      prenom: form.value.prenom,
      telephone: form.value.telephone,
      email: form.value.email,
      password: form.value.password,
    })
    if (res.success) {
      success.value = res.message
      setTimeout(() => router.push('/login'), 2000)
    } else {
      error.value = res.error || 'Erreur lors de l\'inscription'
    }
  } catch (e) {
    error.value = e?.error || e?.message || 'Erreur réseau'
  } finally {
    loading.value = false
  }
}
</script>
