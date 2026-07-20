<template>
  <div class="app-container sghi-app-shell">
    <NotifyHost />
    <template v-if="isAuthPage">
      <router-view />
    </template>
    <PatientShell v-else-if="isPatientShell" />
    <template v-else>
      <HeaderBar :sidebar-open="sidebarOpen" @toggle-sidebar="toggleSidebar" />
      <SideBar v-model="sidebarOpen" variant="staff" />
      <main :class="['layout-app transition-all duration-300 min-h-screen sghi-app-shell', { 'lg:ml-72': sidebarOpen }]">
        <div class="sghi-page w-full max-w-7xl mx-auto px-3 py-3 sm:px-4 sm:py-4 md:px-6 md:py-6 lg:px-8 xl:px-10">
          <router-view />
        </div>
      </main>
    </template>
    <ToastNotification />
  </div>
</template>

<script setup>
import { ref, computed, provide, onMounted, onUnmounted, watch } from 'vue'
import { useRoute } from 'vue-router'
import HeaderBar from './components/HeaderBar.vue'
import SideBar from './components/Sidebar.vue'
import PatientShell from './components/PatientShell.vue'
import NotifyHost from './components/NotifyHost.vue'
import ToastNotification from './components/ToastNotification.vue'
import { getSettings } from './api'
import { isStaff, isAuthenticated, isStaffPatientPreview } from './utils/auth'
import { applySiteTheme } from './utils/siteBranding'

const route = useRoute()
const sidebarOpen = ref(window.innerWidth >= 1024)
const siteSettings = ref({ nom_site: 'SGHI Medical', logo_url: null })

const handleResize = () => {
  // Desktop : menu toujours ouvert. Mobile : ne pas fermer au resize (barre d’adresse).
  if (window.innerWidth >= 1024) sidebarOpen.value = true
}

provide('siteSettings', siteSettings)

const loadSiteSettings = async () => {
  try {
    siteSettings.value = await getSettings()
    localStorage.setItem('siteSettings', JSON.stringify(siteSettings.value))
    applySiteTheme(siteSettings.value)
    if (siteSettings.value.nom_site) {
      document.title = `${siteSettings.value.nom_site} — CHU Brazzaville`
    }
  } catch (e) {
    const cached = localStorage.getItem('siteSettings')
    if (cached) siteSettings.value = JSON.parse(cached)
  }
}

provide('reloadSiteSettings', loadSiteSettings)

const AUTH_PAGES = ['/login', '/login-staff', '/verify-mfa', '/register', '/forgot-password', '/reset-password']

const isAuthPage = computed(() => {
  if (!route || !route.path) return false
  return AUTH_PAGES.includes(route.path)
})

const isPatientShell = computed(() => {
  if (isAuthPage.value) return false
  if (isStaffPatientPreview()) return true
  if (isAuthenticated() && isStaff()) return false
  return true
})

const isStaffShell = computed(() => !isPatientShell.value && !isAuthPage.value)

onMounted(() => {
  loadSiteSettings()
  window.addEventListener('site-settings-updated', loadSiteSettings)
  window.addEventListener('resize', handleResize)
})

onUnmounted(() => {
  window.removeEventListener('resize', handleResize)
})

watch(
  () => [isPatientShell.value, isStaffShell.value],
  () => {
    document.body.classList.toggle('layout-app', isStaffShell.value)
  },
  { immediate: true },
)

const toggleSidebar = () => {
  sidebarOpen.value = !sidebarOpen.value
}
</script>

<style>
.app-container {
  min-height: 100vh;
  overflow-x: hidden;
}
</style>
