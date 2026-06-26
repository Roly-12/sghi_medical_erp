<template>
  <div class="min-h-screen flex items-center justify-center p-4 sghi-pattern bg-sghi-cream dark:bg-[#0f1a17]">
    <div class="sghi-card w-full max-w-md p-8 md:p-10">
      <div class="text-center mb-6">
        <span class="material-symbols-outlined text-4xl text-sghi-teal">mark_email_read</span>
        <h1 class="font-display text-2xl font-bold text-sghi-ink mt-2">Vérification MFA</h1>
        <p class="text-sghi-muted text-sm mt-2">Code envoyé à<br><strong class="text-sghi-ink">{{ email }}</strong></p>
      </div>

      <div class="flex justify-end mb-4">
        <ThemeToggle />
      </div>

      <div v-if="error" class="mb-4 px-4 py-3 rounded-xl bg-red-50 text-red-700 text-sm border border-red-100">
        {{ error }}
      </div>
      <div v-if="info" class="mb-4 px-4 py-3 rounded-xl bg-sghi-teal-soft text-sghi-teal text-sm border border-sghi-teal/10">
        {{ info }}
      </div>

      <form @submit.prevent="verify">
        <input
          v-model="code"
          type="text"
          inputmode="numeric"
          autocomplete="one-time-code"
          placeholder="000000"
          class="sghi-input text-center text-2xl tracking-[0.4em] mb-4"
          maxlength="6"
          required
          :disabled="loading"
        />

        <button
          type="submit"
          :disabled="loading || code.length < 6"
          class="sghi-btn-primary w-full !py-3 disabled:opacity-50"
        >
          {{ loading ? 'Vérification en cours...' : 'Valider le code' }}
        </button>
      </form>

      <button
        type="button"
        @click="resendCode"
        :disabled="resendLoading"
        class="w-full mt-4 text-sghi-teal text-sm font-medium disabled:opacity-50"
      >
        {{ resendLoading ? 'Envoi...' : 'Renvoyer le code' }}
      </button>

      <div class="mt-4 text-center text-sm text-sghi-muted space-y-2">
        <router-link to="/login" class="block hover:text-sghi-teal">← Connexion patient</router-link>
        <router-link to="/login-staff" class="block hover:text-sghi-teal">← Connexion staff</router-link>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { sendMFA, verifyMFA } from '../api'
import { getHomeRoute, persistUser } from '../utils/auth'
import ThemeToggle from '../components/ThemeToggle.vue'

const router = useRouter()
const email = ref('')
const code = ref('')
const error = ref('')
const info = ref('')
const loading = ref(false)
const resendLoading = ref(false)

onMounted(() => {
  const raw = sessionStorage.getItem('mfa_email') || localStorage.getItem('mfa_email') || ''
  email.value = raw.trim().toLowerCase()
  if (!email.value) router.push('/login')
})

const verify = async () => {
  if (loading.value) return
  loading.value = true
  error.value = ''
  info.value = ''

  try {
    const response = await verifyMFA(email.value, code.value)
    if (response?.success) {
      localStorage.setItem('isAuthenticated', 'true')
      if (response.access_token) localStorage.setItem('access_token', response.access_token)
      if (response.refresh_token) localStorage.setItem('refresh_token', response.refresh_token)
      if (response.user) persistUser(response.user)
      sessionStorage.removeItem('mfa_email')
      await router.push(getHomeRoute())
    } else {
      error.value = response?.error || 'Code invalide'
    }
  } catch (err) {
    error.value = err.error || err.detail || 'Erreur de vérification'
  } finally {
    loading.value = false
  }
}

const resendCode = async () => {
  resendLoading.value = true
  error.value = ''
  try {
    await sendMFA(email.value)
    info.value = 'Nouveau code envoyé par email'
  } catch (err) {
    error.value = err.error || 'Impossible de renvoyer le code'
  } finally {
    resendLoading.value = false
  }
}
</script>
