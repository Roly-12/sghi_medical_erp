<template>
  <button @click="toggleTheme" class="p-2 rounded-lg hover:bg-sghi-sand dark:hover:bg-slate-800 text-sghi-muted transition" :title="isDark ? 'Mode clair' : 'Mode sombre'">
    <span class="material-symbols-outlined">
      {{ isDark ? 'light_mode' : 'dark_mode' }}
    </span>
  </button>
</template>

<script setup>
import { ref, onMounted, onUnmounted } from 'vue'
import { loadTheme, toggleTheme as flipTheme, isDarkTheme } from '../utils/theme'

const isDark = ref(false)

const sync = () => { isDark.value = isDarkTheme() }

const toggleTheme = () => {
  flipTheme()
  sync()
}

onMounted(() => {
  isDark.value = loadTheme()
  window.addEventListener('sghi-theme-change', sync)
})

onUnmounted(() => {
  window.removeEventListener('sghi-theme-change', sync)
})
</script>
