<template>
  <div class="space-y-4">
    <router-link to="/medecin" class="text-sm text-sghi-teal font-medium inline-flex items-center gap-1">
      <span class="material-symbols-outlined text-base">arrow_back</span>
      Retour espace médecin
    </router-link>
    <MedicalMessaging />
  </div>
</template>

<script setup>
import MedicalMessaging from '../components/MedicalMessaging.vue'
</script>
