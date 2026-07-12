<template>
  <div class="min-h-screen sghi-app-shell sghi-pattern">
    <button
      v-if="showMobileMenu"
      type="button"
      class="lg:hidden fixed top-4 right-4 z-50 p-2.5 rounded-xl bg-sghi-white border border-sghi-border shadow-md text-sghi-ink"
      aria-label="Menu"
      @click="sidebarOpen = !sidebarOpen"
    >
      <span class="material-symbols-outlined">{{ sidebarOpen ? 'close' : 'menu' }}</span>
    </button>

    <SideBar v-model="sidebarOpen" variant="patient" />
    <main :class="['min-h-screen transition-all duration-300', { 'lg:ml-72': sidebarOpen }]">
      <div class="sghi-patient-content sghi-page w-full max-w-[26rem] sm:max-w-md md:max-w-2xl lg:max-w-5xl xl:max-w-7xl mx-auto px-3 py-3 sm:px-4 sm:py-4 md:px-6 md:py-6 lg:px-8 xl:px-10 flex flex-col min-h-screen">
        <StaffPreviewBanner />
        <router-view />
        <SiteFooter class="hidden md:block mt-auto" />
      </div>
    </main>
    <PatientMobileNav @navigate="sidebarOpen = false" />
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted, computed } from 'vue'
import SideBar from './Sidebar.vue'
import SiteFooter from './SiteFooter.vue'
import StaffPreviewBanner from './StaffPreviewBanner.vue'
import PatientMobileNav from './PatientMobileNav.vue'
import { isPatient as checkPatient, isStaff as checkStaff } from '../utils/auth'

const sidebarOpen = ref(window.innerWidth >= 1024)
const showMobileMenu = computed(() => !(checkPatient() && !checkStaff()))

const handleResize = () => {
  sidebarOpen.value = window.innerWidth >= 1024
}

onMounted(() => {
  window.addEventListener('resize', handleResize)
})

onUnmounted(() => {
  window.removeEventListener('resize', handleResize)
})
</script>
