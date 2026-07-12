<template>
  <nav v-if="visible" class="sghi-mobile-nav" aria-label="Navigation patient">
    <router-link
      v-for="item in items"
      :key="item.to"
      :to="item.to"
      @click="$emit('navigate')"
    >
      <span class="material-symbols-outlined text-[1.35rem]">{{ item.icon }}</span>
      <span>{{ item.label }}</span>
    </router-link>
  </nav>
</template>

<script setup>
import { computed } from 'vue'
import { isPatient as checkPatient, isStaff as checkStaff } from '../utils/auth'

defineEmits(['navigate'])

const visible = computed(() => checkPatient() && !checkStaff())

const items = [
  { to: '/mon-espace', icon: 'dashboard', label: 'Accueil' },
  { to: '/rendez-vous', icon: 'calendar_month', label: 'RDV' },
  { to: '/messages', icon: 'chat', label: 'Messages' },
  { to: '/billing', icon: 'receipt_long', label: 'Factures' },
  { to: '/profil', icon: 'person', label: 'Profil' },
]
</script>
