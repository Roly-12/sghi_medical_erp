<template>
  <div class="min-h-screen sghi-app-shell sghi-pattern">
    <button
      type="button"
      class="lg:hidden fixed top-3 left-3 z-[60] flex items-center gap-1.5 px-3 py-2.5 rounded-xl bg-sghi-white border border-sghi-border shadow-md text-sghi-ink"
      :aria-expanded="sidebarOpen"
      aria-label="Ouvrir le menu"
      @click="sidebarOpen = !sidebarOpen"
    >
      <span class="material-symbols-outlined text-[22px]">{{ sidebarOpen ? 'close' : 'menu' }}</span>
      <span class="text-sm font-semibold">Menu</span>
    </button>

    <SideBar v-model="sidebarOpen" variant="patient" />
    <main :class="['min-h-screen transition-all duration-300', { 'lg:ml-72': sidebarOpen }]">
      <div class="sghi-patient-content sghi-page w-full max-w-[26rem] sm:max-w-md md:max-w-2xl lg:max-w-5xl xl:max-w-7xl mx-auto px-3 pt-16 pb-3 sm:px-4 sm:pt-4 sm:py-4 md:px-6 md:py-6 lg:px-8 xl:px-10 flex flex-col min-h-screen">
        <StaffPreviewBanner />
        <router-view />
        <SiteFooter class="hidden md:block mt-auto" />
      </div>
    </main>
    <PatientMobileNav @navigate="sidebarOpen = false" />
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted } from 'vue'
import SideBar from './Sidebar.vue'
import SiteFooter from './SiteFooter.vue'
import StaffPreviewBanner from './StaffPreviewBanner.vue'
import PatientMobileNav from './PatientMobileNav.vue'

const sidebarOpen = ref(window.innerWidth >= 1024)

/** Ne pas forcer la fermeture sur mobile : le resize de la barre d’adresse tuait le menu. */
const handleResize = () => {
  if (window.innerWidth >= 1024) sidebarOpen.value = true
}

onMounted(() => {
  window.addEventListener('resize', handleResize)
})

onUnmounted(() => {
  window.removeEventListener('resize', handleResize)
})
</script>
