<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold">Notifications</h2>
    <div v-if="loading" class="text-gray-500">Chargement...</div>
    <div v-else-if="!notifs.length" class="rounded-xl border bg-white p-8 text-center text-gray-500">
      Aucune alerte pour le moment
    </div>
    <div v-else class="space-y-3">
      <div
        v-for="(n, i) in notifs"
        :key="i"
        class="rounded-xl border p-4 flex gap-3"
        :class="{
          'bg-red-50 border-red-200': n.type === 'error',
          'bg-yellow-50 border-yellow-200': n.type === 'warning',
          'bg-blue-50 border-blue-200': n.type === 'info',
        }"
      >
        <span class="material-symbols-outlined">
          {{ n.type === 'error' ? 'error' : n.type === 'warning' ? 'warning' : 'info' }}
        </span>
        <div>
          <p class="font-semibold">{{ n.title }}</p>
          <p class="text-sm text-gray-600">{{ n.message }}</p>
        </div>
      </div>
    </div>
  </div>
</template>
<script setup>
import { ref, onMounted } from 'vue'
import { getNotifications } from '../api'
const notifs = ref([])
const loading = ref(true)
onMounted(async () => {
  try {
    notifs.value = await getNotifications()
  } finally {
    loading.value = false
  }
})
</script>
