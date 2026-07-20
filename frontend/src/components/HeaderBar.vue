<template>
  <header class="fixed top-0 left-0 right-0 z-[57] h-16 sghi-header-bar">
    <div class="flex items-center justify-between gap-2 px-3 sm:px-4 md:px-6 h-full">
      <div class="flex items-center gap-2 sm:gap-3 min-w-0">
        <button
          type="button"
          @click="toggleSidebar"
          class="lg:hidden shrink-0 inline-flex items-center gap-1 px-2.5 py-2 rounded-lg bg-sghi-teal-soft text-sghi-teal hover:bg-sghi-teal hover:text-white transition"
          :aria-expanded="sidebarOpen"
          aria-label="Ouvrir le menu"
        >
          <span class="material-symbols-outlined text-[22px]">{{ sidebarOpen ? 'close' : 'menu' }}</span>
          <span class="text-sm font-semibold">Menu</span>
        </button>
        <SiteLogo size="sm" class="shrink-0 hidden sm:flex" />
        <div class="hidden sm:block min-w-0">
          <h1 class="font-display text-base font-bold text-sghi-ink leading-tight truncate">{{ siteSettings.nom_site || 'SGHI Medical' }}</h1>
          <p class="text-[10px] uppercase tracking-wider text-sghi-sage font-semibold">
            {{ roleLabel }} · Brazzaville
          </p>
        </div>
      </div>

      <!-- Date et heure centrée (desktop) -->
      <div class="hidden md:block text-center flex-1">
        <p class="text-sm font-medium text-sghi-ink">{{ currentDateTime }}</p>
      </div>

      <div class="flex items-center gap-1.5 sm:gap-3 shrink-0">
        <!-- Thème -->
        <ThemeToggle />

        <router-link :to="isPatientUser ? '/messages' : '/notifications'" class="relative p-2 rounded-lg hover:bg-sghi-sand text-sghi-muted shrink-0" :title="isPatientUser ? 'Messages' : 'Notifications'">
          <span class="material-symbols-outlined">{{ isPatientUser ? 'mail' : 'notifications' }}</span>
          <span v-if="unreadCount > 0" class="absolute -top-0.5 -right-0.5 w-4 h-4 bg-red-500 text-white text-[10px] rounded-full flex items-center justify-center">
            {{ unreadCount }}
          </span>
        </router-link>

        <router-link to="/profil" class="relative p-1 rounded-full hover:ring-2 hover:ring-sghi-teal transition" title="Mon profil">
          <img 
            v-if="userPhoto" 
            :src="userPhoto" 
            :alt="displayName" 
            class="w-8 h-8 rounded-full object-cover border border-sghi-border"
          />
          <span v-else class="material-symbols-outlined text-2xl text-sghi-muted">account_circle</span>
        </router-link>

        <div class="hidden md:flex flex-col items-end">
          <span class="text-sm font-semibold text-sghi-ink">{{ displayName }}</span>
          <span v-if="patientId" class="text-[10px] text-sghi-sage font-mono">{{ patientId }}</span>
        </div>
        
        <button type="button" @click="logout" class="p-2 rounded-lg text-red-500/80 hover:bg-red-50 hover:text-red-600 transition" title="Déconnexion">
          <span class="material-symbols-outlined">logout</span>
        </button>
      </div>
    </div>
  </header>
</template>

<script setup>
import { ref, inject, computed, onMounted, onUnmounted } from 'vue'
import { useRouter } from 'vue-router'
import { logout as apiLogout, getMe } from '../api'
import { performLogout } from '../utils/auth'
import SiteLogo from './SiteLogo.vue'
import ThemeToggle from './ThemeToggle.vue'
import { isPatient, isStaff, getDisplayName, getCurrentUser, getUserRole, getRoleLabel } from '../utils/auth'
import { useEventStream } from '../composables/useEventStream'
import { unreadMessagesCount, incrementUnreadMessages } from '../composables/unreadMessages'

const router = useRouter()
const siteSettings = inject('siteSettings', ref({ nom_site: 'SGHI Medical', logo_url: null }))
const isPatientUser = computed(() => isPatient() && !isStaff())
const displayName = computed(() => getDisplayName())
const roleLabel = computed(() => getRoleLabel(getUserRole()) || (isPatientUser.value ? 'Espace patient' : 'Personnel hospitalier'))
const userPhoto = ref(null)
const currentDateTime = ref('')
let interval = null

const patientId = computed(() => {
  if (!isPatientUser.value) return null
  const user = getCurrentUser()
  return user.identifiant || null
})

const updateDateTime = () => {
  const now = new Date()
  currentDateTime.value = now.toLocaleString('fr-FR', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
  })
}

const loadUserPhoto = async () => {
  try {
    const user = await getMe()
    userPhoto.value = user?.photo || null
  } catch {
    userPhoto.value = null
  }
}

// Badge temps réel (SSE) : pour le staff, nombre d'alertes opérationnelles actives ;
// pour un patient, nombre de messages non lus reçus de son médecin (état partagé,
// remis à zéro par la vue messagerie une fois les messages effectivement consultés).
const staffNotifCount = ref(0)
const unreadCount = computed(() => isPatientUser.value ? unreadMessagesCount.value : staffNotifCount.value)

useEventStream({
  onNotification: (data) => {
    if (!isPatientUser.value) staffNotifCount.value = (data.items || []).length
  },
  onMessage: () => {
    if (isPatientUser.value) incrementUnreadMessages()
  },
})

onMounted(() => {
  loadUserPhoto()
  updateDateTime()
  interval = setInterval(updateDateTime, 10000) // Mise à jour toutes les 10s
})

onUnmounted(() => {
  if (interval) clearInterval(interval)
})

defineProps({
  sidebarOpen: { type: Boolean, default: false },
})

const emit = defineEmits(['toggle-sidebar'])
const toggleSidebar = () => emit('toggle-sidebar')

const logout = async () => {
  await performLogout(router, apiLogout)
}
</script>