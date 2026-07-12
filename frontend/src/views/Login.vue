<template>
  <div class="min-h-screen flex items-center justify-center p-4 sghi-pattern sghi-app-shell">
    <div class="sghi-card w-full max-w-md p-8 md:p-10">
      <div class="text-center mb-8">
        <SiteLogo size="xl" class="mx-auto mb-4" />
        <h1 class="font-display text-2xl font-bold text-sghi-ink">Connexion patient</h1>
        <p class="text-sghi-muted text-sm mt-1">{{ siteName }} — vérification MFA par email</p>
      </div>

      <div v-if="redirectHint" class="mb-4 px-4 py-3 rounded-xl bg-sghi-teal-soft text-sghi-teal text-sm border border-sghi-teal/10">
        Connectez-vous pour {{ redirectHint }}
      </div>

      <div v-if="loggedOut" class="mb-4 px-4 py-3 rounded-xl bg-green-50 text-green-800 text-sm border border-green-100">
        Vous êtes déconnecté. Connectez-vous avec un autre compte.
      </div>

      <div v-if="error" class="mb-4 px-4 py-3 rounded-xl bg-red-50 text-red-700 text-sm border border-red-100">
        {{ error }}
      </div>

      <div class="flex justify-end mb-2">
        <ThemeToggle />
      </div>

      <form @submit.prevent="handleLogin" class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-sghi-ink mb-1.5">Identifiant</label>
          <input v-model="username" type="text" class="sghi-input" placeholder="Votre identifiant" required />
        </div>
        <div>
          <div class="flex justify-between items-center mb-1.5">
            <label class="block text-sm font-medium text-sghi-ink">Mot de passe</label>
            <router-link to="/forgot-password" class="text-xs text-sghi-teal hover:underline">Mot de passe oublié ?</router-link>
          </div>
          <PasswordInput v-model="password" placeholder="••••••••" required />
        </div>
        <button type="submit" :disabled="loading" class="sghi-btn-primary w-full !py-3">
          {{ loading ? 'Connexion...' : 'Se connecter' }}
        </button>
      </form>

      <div class="mt-6 text-center text-sm text-sghi-muted space-y-3">
        <p>
          Pas encore de compte ?
          <router-link :to="registerLink" class="text-sghi-teal font-semibold hover:underline">Créer un espace patient</router-link>
        </p>
        <div class="pt-3 border-t border-sghi-border">
          <router-link to="/login-staff" class="inline-flex items-center gap-1 text-sghi-ink font-semibold hover:text-sghi-teal">
            <span class="material-symbols-outlined text-base">badge</span>
            Connexion staff
          </router-link>
          <p class="text-xs mt-1">Médecins, secrétaires, pharmacie, laboratoire, comptabilité…</p>
        </div>
        <router-link to="/accueil" class="inline-block text-sghi-muted hover:text-sghi-teal">← Retour à l'accueil</router-link>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, inject } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { login } from '../api'
import { getHomeRoute, persistUser } from '../utils/auth'
import { getLoginRedirect } from '../utils/authGate'
import SiteLogo from '../components/SiteLogo.vue'
import ThemeToggle from '../components/ThemeToggle.vue'
import PasswordInput from '../components/PasswordInput.vue'

const siteSettings = inject('siteSettings', ref({ nom_site: 'SGHI Medical' }))
const siteName = computed(() => siteSettings.value?.nom_site || 'SGHI Medical')

const router = useRouter()
const route = useRoute()
const username = ref('')
const password = ref('')
const loading = ref(false)
const error = ref('')

const loggedOut = computed(() => route.query.logout === '1')

const redirectHint = computed(() => {
  const reason = route.query.reason
  if (reason === 'action' || reason === 'confirmer votre rendez-vous') return 'confirmer votre rendez-vous'
  if (reason === 'passer commande') return 'passer commande'
  if (reason === 'consulter vos résultats') return 'consulter vos résultats'
  if (route.query.redirect) return 'continuer'
  return null
})

const registerLink = computed(() => {
  const redirect = getLoginRedirect(route)
  return redirect ? { path: '/register', query: { redirect } } : '/register'
})

const handleLogin = async () => {
  if (!username.value || !password.value) {
    error.value = 'Veuillez remplir tous les champs'
    return
  }

  loading.value = true
  error.value = ''

  try {
    const response = await login(username.value, password.value)

    if (response && response.success === true) {
      if (response.mfa_required) {
        sessionStorage.setItem('mfa_email', response.email)
        router.push('/verify-mfa')
        return
      }
      localStorage.setItem('isAuthenticated', 'true')
      if (response.access_token) {
        localStorage.setItem('access_token', response.access_token)
      }
      if (response.refresh_token) {
        localStorage.setItem('refresh_token', response.refresh_token)
      }
      if (response.user) {
        persistUser(response.user)
      }
      const redirect = getLoginRedirect(route)
      router.push(redirect || getHomeRoute())
    } else {
      error.value = response?.error || 'Identifiants invalides'
    }
  } catch (err) {
    error.value = err.error || err.detail || 'Erreur de connexion au serveur'
  } finally {
    loading.value = false
  }
}
</script>
