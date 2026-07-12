<template>
  <footer class="mt-auto pt-10 pb-8 border-t border-sghi-border">
    <div class="flex flex-col sm:flex-row items-center justify-between gap-4 text-sm text-sghi-muted">
      <p class="font-medium text-sghi-ink">{{ siteName }} · Brazzaville, République du Congo</p>
      <nav class="flex items-center gap-6">
        <router-link to="/a-propos" class="hover:text-sghi-teal font-medium transition">À propos</router-link>
        <router-link to="/contact" class="hover:text-sghi-teal font-medium transition">Contact</router-link>
      </nav>
    </div>
  </footer>
</template>

<script setup>
import { inject, ref, computed } from 'vue'

const siteSettings = inject('siteSettings', ref({ nom_site: 'SGHI Medical' }))
const siteName = computed(() => siteSettings.value?.nom_site || 'SGHI Medical')
</script>
