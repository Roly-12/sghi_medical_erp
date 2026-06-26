<template>
  <div
    v-if="show"
    class="fixed inset-0 z-[60] flex items-center justify-center p-4 bg-sghi-ink/40 backdrop-blur-sm"
    @click.self="$emit('close')"
  >
    <div class="sghi-card w-full max-w-md p-6 md:p-8 text-center">
      <div class="w-14 h-14 mx-auto rounded-2xl bg-sghi-teal-soft flex items-center justify-center mb-4">
        <span class="material-symbols-outlined text-sghi-teal text-3xl">lock</span>
      </div>
      <h3 class="font-display text-xl font-bold text-sghi-ink">Connexion requise</h3>
      <p class="mt-2 text-sm text-sghi-muted leading-relaxed">
        Pour {{ action }}, connectez-vous à votre espace patient ou créez un compte en quelques minutes.
      </p>
      <div class="mt-6 flex flex-col sm:flex-row gap-3 justify-center">
        <router-link :to="loginLink" class="sghi-btn-primary flex-1" @click="$emit('close')">
          Se connecter
        </router-link>
        <router-link to="/register" class="sghi-btn-ghost flex-1" @click="$emit('close')">
          Créer un compte
        </router-link>
      </div>
      <button type="button" class="mt-4 text-sm text-sghi-muted hover:text-sghi-teal" @click="$emit('close')">
        Continuer à parcourir
      </button>
    </div>
  </div>
</template>

<script setup>
import { computed } from 'vue'
import { useRoute } from 'vue-router'

defineProps({
  show: { type: Boolean, default: false },
  action: { type: String, default: 'continuer' },
})
defineEmits(['close'])

const route = useRoute()
const loginLink = computed(() => ({
  path: '/login',
  query: { redirect: route.fullPath, reason: 'action' },
}))
</script>
