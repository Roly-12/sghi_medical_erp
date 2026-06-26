<template>
  <div :class="['app-container', { dark: isDark }]">
    <NotifyHost />
    <template v-if="isAuthPage">
      <router-view />
    </template>
    <PatientShell v-else-if="isPatientShell" />
    <template v-else>
      <HeaderBar @toggle-sidebar="toggleSidebar" />
      <SideBar v-model="sidebarOpen" variant="staff" />
      <main class="layout-app transition-all duration-300 min-h-screen bg-sghi-cream dark:bg-[#0f1a17] lg:ml-72">
        <div class="p-4 md:p-6 max-w-[1400px]">
          <router-view />
        </div>
      </main>
    </template>
    <ToastNotification />
  </div>
</template>

<script setup>
import { ref, computed, provide, onMounted, watch } from 'vue'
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
const isDark = ref(false)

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

// ✅ Fonction pour charger le thème
const loadTheme = () => {
  const saved = localStorage.getItem('theme')
  if (saved === 'dark') {
    isDark.value = true
    document.documentElement.classList.add('dark')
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
  loadTheme()
  window.addEventListener('site-settings-updated', loadSiteSettings)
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
}
</style>