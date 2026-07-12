<template>
  <div class="min-h-screen flex items-center justify-center p-4 sghi-pattern sghi-app-shell">
    <div class="sghi-card w-full max-w-md p-8 md:p-10">
      <div class="text-center mb-8">
        <SiteLogo size="xl" class="mx-auto mb-4" />
        <h1 class="font-display text-2xl font-bold text-sghi-ink">Connexion personnel</h1>
        <p class="text-sghi-muted text-sm mt-1">Staff CHU — vérification MFA par email</p>
      </div>

      <div class="flex justify-end mb-2">
        <ThemeToggle />
      </div>

      <div v-if="loggedOut" class="mb-4 px-4 py-3 rounded-xl bg-green-50 text-green-800 text-sm border border-green-100">
        Vous êtes déconnecté.
      </div>
      <div v-if="sessionExpired" class="mb-4 px-4 py-3 rounded-xl bg-amber-50 text-amber-900 text-sm border border-amber-100">
        Session expirée. Veuillez vous reconnecter.
      </div>

      <div v-if="error" class="mb-4 px-4 py-3 rounded-xl bg-red-50 text-red-700 text-sm border border-red-100">
        {{ error }}
      </div>

      <div v-if="forgotMsg" class="mb-4 px-4 py-3 rounded-xl bg-blue-50 text-blue-800 text-sm border border-blue-100">
        {{ forgotMsg }}
      </div>

      <form @submit.prevent="handleLogin" class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-sghi-ink mb-1.5">Identifiant (email)</label>
          <input v-model="username" type="text" class="sghi-input" placeholder="ex. medecin@sghi.local" required />
        </div>
        <div>
          <label class="block text-sm font-medium text-sghi-ink mb-1.5">Mot de passe</label>
          <PasswordInput v-model="password" placeholder="••••••••" required />
        </div>
        <button type="submit" :disabled="loading" class="sghi-btn-primary w-full !py-3">
          {{ loading ? 'Connexion...' : 'Se connecter' }}
        </button>
      </form>

      <div class="mt-4 text-center">
        <button type="button" class="text-sm text-sghi-teal hover:underline" :disabled="forgotLoading" @click="handleForgot">
          {{ forgotLoading ? 'Envoi...' : 'Mot de passe oublié ?' }}
        </button>
        <p class="text-xs text-sghi-muted mt-1">La demande sera traitée par l'administrateur.</p>
      </div>

      <div class="mt-6 text-center text-sm text-sghi-muted space-y-2">
        <router-link to="/login" class="inline-block text-sghi-teal font-semibold hover:underline">← Connexion patient</router-link>
        <router-link to="/accueil" class="block text-sghi-muted hover:text-sghi-teal">Retour à l'accueil</router-link>
      </div>
    </div>

    <div v-if="credentialsPopup" class="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/40" @click.self="closePopup">
      <div class="sghi-card max-w-md w-full p-4 sm:p-6 space-y-4">
        <h2 class="font-display text-xl font-bold text-sghi-ink">{{ credentialsPopup.title || 'Vos identifiants' }}</h2>
        <p class="text-sm text-sghi-muted">Conservez ces informations en lieu sûr.</p>
        <div class="rounded-xl bg-sghi-sand/60 p-4 space-y-2 font-mono text-sm">
          <p><span class="text-sghi-muted">Identifiant :</span> <strong>{{ credentialsPopup.username }}</strong></p>
          <p v-if="credentialsPopup.password"><span class="text-sghi-muted">Mot de passe :</span> <strong>{{ credentialsPopup.password }}</strong></p>
        </div>
        <p v-if="credentialsPopup.message" class="text-sm text-sghi-ink whitespace-pre-line">{{ credentialsPopup.message }}</p>
        <button type="button" class="sghi-btn-primary w-full" @click="closePopup">J'ai noté mes identifiants</button>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { login, forgotPassword, ackCredentialsPopup } from '../api'
import { getHomeRoute, persistUser } from '../utils/auth'
import { getLoginRedirect } from '../utils/authGate'
import SiteLogo from '../components/SiteLogo.vue'
import ThemeToggle from '../components/ThemeToggle.vue'
import PasswordInput from '../components/PasswordInput.vue'

const router = useRouter()
const route = useRoute()
const username = ref('')
const password = ref('')
const loading = ref(false)
const forgotLoading = ref(false)
const error = ref('')
const forgotMsg = ref('')
const credentialsPopup = ref(null)

const loggedOut = computed(() => route.query.logout === '1')
const sessionExpired = computed(() => route.query.session === 'expired')

const finishLogin = async (response) => {
  if (response?.mfa_required) {
    sessionStorage.setItem('mfa_email', response.email)
    await router.push('/verify-mfa')
    return
  }
  localStorage.setItem('isAuthenticated', 'true')
  if (response.access_token) localStorage.setItem('access_token', response.access_token)
  if (response.refresh_token) localStorage.setItem('refresh_token', response.refresh_token)
  if (response.user) persistUser(response.user)
  if (response.credentials_popup) {
    credentialsPopup.value = response.credentials_popup
    return
  }
  const redirect = getLoginRedirect(route)
  await router.push(redirect || getHomeRoute())
}

const closePopup = async () => {
  try { await ackCredentialsPopup() } catch (_) {}
  credentialsPopup.value = null
  const redirect = getLoginRedirect(route)
  await router.push(redirect || getHomeRoute())
}

const handleLogin = async () => {
  loading.value = true
  error.value = ''
  forgotMsg.value = ''
  try {
    const response = await login(username.value, password.value, true)
    if (response?.success) {
      if (response.mfa_required) {
        sessionStorage.setItem('mfa_email', response.email)
        await router.push('/verify-mfa')
        return
      }
      await finishLogin(response)
    } else {
      error.value = response?.error || 'Identifiants invalides'
    }
  } catch (err) {
    error.value = err.error || err.detail || 'Erreur de connexion'
  } finally {
    loading.value = false
  }
}

const handleForgot = async () => {
  if (!username.value.trim()) {
    error.value = 'Saisissez votre identifiant avant de demander une réinitialisation'
    return
  }
  forgotLoading.value = true
  error.value = ''
  try {
    const res = await forgotPassword(username.value.trim())
    forgotMsg.value = res?.message || 'Demande envoyée à l\'administrateur.'
  } catch (err) {
    error.value = err.error || 'Erreur lors de la demande'
  } finally {
    forgotLoading.value = false
  }
}
</script>
