<template>
  <div class="space-y-4">
    <router-link to="/medecin" class="text-sm text-sghi-teal font-medium inline-flex items-center gap-1">
      <span class="material-symbols-outlined text-base">arrow_back</span>
      Retour espace médecin
    </router-link>
    <AppointmentsStaff
      :mine-only="true"
      title="Mes rendez-vous"
      subtitle="Uniquement les RDV qui vous sont assignés."
    />
  </div>
</template>

<script setup>
import AppointmentsStaff from './AppointmentsStaff.vue'
</script>
