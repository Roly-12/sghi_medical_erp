<template>
  <div
    v-if="preview"
    class="mb-4 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900"
  >
    <div class="flex items-start gap-2">
      <span class="material-symbols-outlined text-amber-700 shrink-0">visibility</span>
      <p>
        <strong>Mode aperçu portail patient</strong> — consultation seule.
        Les réservations, commandes et actions patient sont désactivées.
      </p>
    </div>
    <button
      type="button"
      class="shrink-0 rounded-lg bg-amber-800 px-4 py-2 text-white text-xs font-semibold hover:bg-amber-900"
      @click="exitPreview"
    >
      Retour à mon espace
    </button>
  </div>
</template>

<script setup>
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { isStaffPatientPreview, setStaffPatientPreview, getHomeRoute } from '../utils/auth'

const router = useRouter()
const preview = computed(() => isStaffPatientPreview())

const exitPreview = () => {
  setStaffPatientPreview(false)
  router.push(getHomeRoute())
}
</script>
