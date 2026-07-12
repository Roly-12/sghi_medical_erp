<template>
  <div class="min-h-screen flex items-center justify-center p-4 sghi-pattern sghi-app-shell">
    <div class="sghi-card w-full max-w-md p-8 md:p-10">
      <div class="text-center mb-8">
        <h1 class="font-display text-2xl font-bold text-sghi-ink">Créer un compte patient</h1>
        <p class="text-sghi-muted text-sm mt-1">Accédez à vos résultats et factures</p>
      </div>

      <div class="flex justify-end mb-2">
        <ThemeToggle />
      </div>

      <div v-if="error" class="mb-4 px-4 py-3 rounded-xl bg-red-50 text-red-700 text-sm border border-red-100">{{ error }}</div>
      <div v-if="success" class="mb-4 px-4 py-3 rounded-xl bg-green-50 text-green-800 text-sm border border-green-100">{{ success }}</div>

      <form @submit.prevent="submit" class="space-y-3">
        <input v-model="form.nom" placeholder="Nom" class="sghi-input" required />
        <input v-model="form.prenom" placeholder="Prénom" class="sghi-input" required />
        <input v-model="form.telephone" placeholder="Téléphone" class="sghi-input" required />
        <input v-model="form.email" type="email" placeholder="Email (identifiant unique)" class="sghi-input" required />
        <PasswordInput v-model="form.password" placeholder="Mot de passe (8 car. min.)" required minlength="8" />
        <PasswordInput v-model="form.password2" placeholder="Confirmer mot de passe" required />
        <button type="submit" :disabled="loading" class="sghi-btn-primary w-full !py-3">
          {{ loading ? 'Création...' : 'Créer mon compte' }}
        </button>
      </form>
      <p class="text-center text-sm mt-4 text-sghi-muted">
        Déjà inscrit ?
        <router-link to="/login" class="text-sghi-teal hover:underline">Se connecter</router-link>
      </p>
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { registerPatient } from '../api'
import ThemeToggle from '../components/ThemeToggle.vue'
import PasswordInput from '../components/PasswordInput.vue'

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
