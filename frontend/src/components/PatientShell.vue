<template>
  <div class="min-h-screen bg-sghi-cream dark:bg-[#0f1a17] sghi-pattern">
    <button
      type="button"
      class="lg:hidden fixed top-4 right-4 z-50 p-2.5 rounded-xl bg-white dark:bg-slate-800 border border-sghi-border dark:border-gray-700 shadow-md text-sghi-ink dark:text-white"
      aria-label="Menu"
      @click="sidebarOpen = !sidebarOpen"
    >
      <span class="material-symbols-outlined">{{ sidebarOpen ? 'close' : 'menu' }}</span>
    </button>

    <SideBar v-model="sidebarOpen" variant="patient" />
    <main class="min-h-screen transition-all duration-300 lg:ml-72">
      <div class="p-4 md:p-6 lg:p-8 w-full max-w-[1400px] flex flex-col min-h-[calc(100vh-2rem)]">
        <StaffPreviewBanner />
        <router-view />
        <SiteFooter />
      </div>
    </main>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import SideBar from './Sidebar.vue'
import SiteFooter from './SiteFooter.vue'
import StaffPreviewBanner from './StaffPreviewBanner.vue'

const sidebarOpen = ref(window.innerWidth >= 1024)
</script>
