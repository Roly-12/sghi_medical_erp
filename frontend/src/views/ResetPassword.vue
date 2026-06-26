<template>
  <div class="min-h-screen flex items-center justify-center p-4 sghi-pattern bg-sghi-cream">
    <div class="sghi-card w-full max-w-md p-8 md:p-10">
      <div class="text-center mb-8">
        <SiteLogo size="xl" variant="light" class="mx-auto mb-4" />
        <h1 class="font-display text-2xl font-bold text-sghi-ink">Nouveau mot de passe</h1>
      </div>

      <div v-if="!token" class="text-red-600 text-sm">Lien invalide — demandez un nouveau lien depuis la connexion patient.</div>

      <div v-if="success" class="px-4 py-3 rounded-xl bg-green-50 text-green-800 text-sm">
        {{ success }}
        <router-link to="/login" class="block mt-3 text-sghi-teal font-semibold">Se connecter</router-link>
      </div>

      <div v-if="error" class="mb-4 px-4 py-3 rounded-xl bg-red-50 text-red-700 text-sm">{{ error }}</div>

      <form v-if="token && !success" @submit.prevent="submit" class="space-y-4">
        <div>
          <label class="block text-sm font-medium mb-1.5">Nouveau mot de passe</label>
          <input v-model="password" type="password" class="sghi-input" minlength="6" required />
        </div>
        <div>
          <label class="block text-sm font-medium mb-1.5">Confirmer</label>
          <input v-model="confirm" type="password" class="sghi-input" minlength="6" required />
        </div>
        <button type="submit" :disabled="loading" class="sghi-btn-primary w-full !py-3">
          {{ loading ? 'Enregistrement...' : 'Enregistrer' }}
        </button>
      </form>
    </div>
  </div>
</template>

<script setup>
import { ref, computed } from 'vue'
import { useRoute } from 'vue-router'
import { resetPassword } from '../api'
import SiteLogo from '../components/SiteLogo.vue'

const route = useRoute()
const token = computed(() => route.query.token?.toString() || '')
const password = ref('')
const confirm = ref('')
const loading = ref(false)
const error = ref('')
const success = ref('')

const submit = async () => {
  if (password.value !== confirm.value) {
    error.value = 'Les mots de passe ne correspondent pas'
    return
  }
  loading.value = true
  error.value = ''
  try {
    const res = await resetPassword(token.value, password.value)
    success.value = res?.message || 'Mot de passe mis à jour.'
  } catch (err) {
    error.value = err.error || 'Lien invalide ou expiré'
  } finally {
    loading.value = false
  }
}
</script>
