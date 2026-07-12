<template>
  <div class="min-h-screen flex flex-col sghi-app-shell sghi-pattern">
    <PublicNav />
    <main class="flex-1 max-w-6xl mx-auto w-full px-4 sm:px-6 py-8">
      <router-view />
    </main>
    <div class="max-w-6xl mx-auto w-full px-4 sm:px-6">
      <SiteFooter />
    </div>
  </div>
</template>

<script setup>
import PublicNav from './PublicNav.vue'
import SiteFooter from './SiteFooter.vue'
</script>
