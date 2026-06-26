<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold">Journal d'audit</h2>
    <div class="overflow-x-auto rounded-xl border bg-white">
      <table class="min-w-full text-sm">
        <thead class="bg-gray-50">
          <tr>
            <th class="p-3 text-left">Date</th>
            <th class="p-3 text-left">Utilisateur</th>
            <th class="p-3 text-left">Action</th>
            <th class="p-3 text-left">Méthode</th>
            <th class="p-3 text-left">IP</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="log in logs" :key="log.id" class="border-t">
            <td class="p-3">{{ new Date(log.created_at).toLocaleString('fr-FR') }}</td>
            <td class="p-3">{{ log.user }} ({{ log.role || '-' }})</td>
            <td class="p-3 font-mono text-xs">{{ log.path }}</td>
            <td class="p-3">{{ log.method }}</td>
            <td class="p-3">{{ log.ip_address }}</td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
</template>
<script setup>
import { ref, onMounted } from 'vue'
import { getAuditLogs } from '../api'
const logs = ref([])
onMounted(async () => { logs.value = await getAuditLogs() })
</script>
