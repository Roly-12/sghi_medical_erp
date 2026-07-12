<template>
  <div class="min-h-screen flex items-center justify-center p-4 sghi-pattern sghi-app-shell">
    <div class="sghi-card w-full max-w-md p-8 md:p-10">
      <div class="text-center mb-8">
        <SiteLogo size="xl" class="mx-auto mb-4" />
        <h1 class="font-display text-2xl font-bold text-sghi-ink">Première installation</h1>
        <p class="text-sghi-muted text-sm mt-2">
          Aucun compte n'existe encore. Créez le super administrateur pour démarrer SGHI Medical.
        </p>
      </div>

      <div class="flex justify-end mb-2">
        <ThemeToggle />
      </div>

      <div v-if="error" class="mb-4 px-4 py-3 rounded-xl bg-red-50 text-red-700 text-sm border border-red-100">
        {{ error }}
      </div>

      <form @submit.prevent="submit" class="space-y-3">
        <input v-model="form.prenom" placeholder="Prénom" class="sghi-input" required />
        <input v-model="form.nom" placeholder="Nom" class="sghi-input" required />
        <input v-model="form.email" type="email" placeholder="Email (identifiant de connexion)" class="sghi-input" required />
        <PasswordInput v-model="form.password" placeholder="Mot de passe (8 car. min.)" required minlength="8" />
        <PasswordInput v-model="form.password2" placeholder="Confirmer le mot de passe" required />
        <button type="submit" :disabled="loading" class="sghi-btn-primary w-full !py-3">
          {{ loading ? 'Création...' : 'Créer le super administrateur' }}
        </button>
      </form>

      <p class="text-xs text-sghi-muted text-center mt-6 leading-relaxed">
        Cette page disparaît après création du compte. Les connexions suivantes se font via
        <strong>Connexion personnel</strong> (MFA par email si configuré).
      </p>
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { bootstrapSetup } from '../api'
import { getHomeRoute, persistUser } from '../utils/auth'
import { markSetupComplete } from '../utils/setupGate'
import SiteLogo from '../components/SiteLogo.vue'
import ThemeToggle from '../components/ThemeToggle.vue'
import PasswordInput from '../components/PasswordInput.vue'

const router = useRouter()
const loading = ref(false)
const error = ref('')
const form = ref({
  prenom: '',
  nom: '',
  email: '',
  password: '',
  password2: '',
})

const submit = async () => {
  error.value = ''
  if (form.value.password !== form.value.password2) {
    error.value = 'Les mots de passe ne correspondent pas.'
    return
  }
  loading.value = true
  try {
    const res = await bootstrapSetup({
      email: form.value.email.trim(),
      password: form.value.password,
      nom: form.value.nom.trim(),
      prenom: form.value.prenom.trim(),
    })
    if (!res?.success) {
      error.value = res?.error || 'Impossible de créer le compte.'
      return
    }
    markSetupComplete()
    localStorage.setItem('isAuthenticated', 'true')
    if (res.access_token) localStorage.setItem('access_token', res.access_token)
    if (res.refresh_token) localStorage.setItem('refresh_token', res.refresh_token)
    if (res.user) persistUser(res.user)
    await router.push(getHomeRoute())
  } catch (e) {
    error.value = e.error || e.detail || 'Erreur lors de l\'installation.'
  } finally {
    loading.value = false
  }
}
</script>
