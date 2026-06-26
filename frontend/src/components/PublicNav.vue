<template>
  <header class="sticky top-0 z-50 border-b border-sghi-border/80 bg-white/90 backdrop-blur-md">
    <div class="max-w-6xl mx-auto px-4 sm:px-6 h-16 flex items-center justify-between gap-4">
      <router-link to="/accueil" class="flex items-center gap-3 shrink-0 group">
        <div class="w-10 h-10 rounded-xl bg-gradient-to-br from-sghi-teal to-[#0a4a42] flex items-center justify-center shadow-sm group-hover:shadow-md transition">
          <span class="material-symbols-outlined text-white text-xl">local_hospital</span>
        </div>
        <div class="hidden xs:block sm:block">
          <p class="font-display font-bold text-sghi-ink leading-tight">{{ siteName }}</p>
          <p class="text-[10px] uppercase tracking-widest text-sghi-sage font-semibold">CHU · Brazzaville</p>
        </div>
      </router-link>

      <nav class="hidden md:flex items-center gap-1">
        <router-link
          v-for="link in navLinks"
          :key="link.to"
          :to="link.to"
          class="px-3 py-2 rounded-lg text-sm font-medium text-sghi-muted hover:text-sghi-teal hover:bg-sghi-teal-soft transition"
          active-class="!text-sghi-teal !bg-sghi-teal-soft"
        >
          {{ link.label }}
        </router-link>
      </nav>

      <div class="flex items-center gap-2">
        <template v-if="authenticated">
          <router-link :to="homeRoute" class="sghi-btn-primary text-sm !py-2 !px-4 hidden sm:inline-flex">
            Mon espace
          </router-link>
        </template>
        <template v-else>
          <router-link to="/login" class="sghi-btn-ghost text-sm !py-2 !px-4 hidden sm:inline-flex">
            Connexion
          </router-link>
          <router-link to="/register" class="sghi-btn-primary text-sm !py-2 !px-4">
            Créer un compte
          </router-link>
        </template>
        <button type="button" class="md:hidden p-2 rounded-lg hover:bg-sghi-sand" @click="menuOpen = !menuOpen">
          <span class="material-symbols-outlined">{{ menuOpen ? 'close' : 'menu' }}</span>
        </button>
      </div>
    </div>

    <div v-if="menuOpen" class="md:hidden border-t border-sghi-border bg-white px-4 py-3 space-y-1">
      <router-link
        v-for="link in navLinks"
        :key="link.to"
        :to="link.to"
        class="block px-3 py-2.5 rounded-lg text-sm font-medium text-sghi-muted hover:bg-sghi-teal-soft"
        @click="menuOpen = false"
      >
        {{ link.label }}
      </router-link>
    </div>
  </header>
</template>

<script setup>
import { ref, inject, computed } from 'vue'
import { isAuthenticated, getHomeRoute } from '../utils/auth'

const siteSettings = inject('siteSettings', ref({ nom_site: 'SGHI Medical' }))
const siteName = computed(() => siteSettings.value?.nom_site || 'SGHI Medical')
const authenticated = computed(() => isAuthenticated())
const homeRoute = computed(() => getHomeRoute())
const menuOpen = ref(false)

const navLinks = [
  { to: '/accueil', label: 'Accueil' },
  { to: '/medecins', label: 'Médecins' },
  { to: '/rendez-vous', label: 'Rendez-vous' },
  { to: '/pharmacie-boutique', label: 'Pharmacie' },
]
</script>
