<template>
  <div class="min-h-screen flex items-center justify-center p-4 sghi-pattern bg-sghi-cream">
    <div class="sghi-card w-full max-w-md p-8 md:p-10">
      <div class="text-center mb-8">
        <SiteLogo size="xl" variant="light" class="mx-auto mb-4" />
        <h1 class="font-display text-2xl font-bold text-sghi-ink">Mot de passe oublié</h1>
        <p class="text-sghi-muted text-sm mt-1">Espace patient — réinitialisation par email</p>
      </div>

      <div v-if="success" class="mb-4 px-4 py-3 rounded-xl bg-green-50 text-green-800 text-sm border border-green-100">
        {{ success }}
      </div>
      <div v-if="error" class="mb-4 px-4 py-3 rounded-xl bg-red-50 text-red-700 text-sm border border-red-100">
        {{ error }}
      </div>

      <form v-if="!success" @submit.prevent="submit" class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-sghi-ink mb-1.5">Email ou identifiant patient</label>
          <input v-model="username" type="text" class="sghi-input" required />
        </div>
        <button type="submit" :disabled="loading" class="sghi-btn-primary w-full !py-3">
          {{ loading ? 'Envoi...' : 'Recevoir le lien par email' }}
        </button>
      </form>

      <div class="mt-6 text-center text-sm">
        <router-link to="/login" class="text-sghi-teal font-semibold hover:underline">← Retour connexion patient</router-link>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { forgotPassword } from '../api'
import SiteLogo from '../components/SiteLogo.vue'

const username = ref('')
const loading = ref(false)
const error = ref('')
const success = ref('')

const submit = async () => {
  loading.value = true
  error.value = ''
  try {
    const res = await forgotPassword(username.value.trim())
    success.value = res?.message || 'Si le compte existe, un email a été envoyé.'
  } catch (err) {
    error.value = err.error || 'Erreur lors de la demande'
  } finally {
    loading.value = false
  }
}
</script>
