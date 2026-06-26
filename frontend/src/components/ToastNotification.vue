<template>
  <div class="fixed bottom-4 right-4 z-50 space-y-2">
    <transition-group name="toast">
      <div
        v-for="toast in toasts"
        :key="toast.id"
        :class="['p-4 rounded-lg shadow-lg flex items-center gap-3 min-w-[300px]', toastClass(toast.type)]"
      >
        <span class="material-symbols-outlined">{{ iconFor(toast.type) }}</span>
        <span class="flex-1 text-sm">{{ toast.message }}</span>
        <button @click="removeToast(toast.id)" class="opacity-70 hover:opacity-100">
          <span class="material-symbols-outlined text-sm">close</span>
        </button>
      </div>
    </transition-group>
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted } from 'vue'

const toasts = ref([])
let nextId = 0

const toastClass = (type) => {
  const classes = {
    success: 'bg-green-600 text-white',
    error: 'bg-red-600 text-white',
    warning: 'bg-yellow-500 text-black',
    info: 'bg-blue-600 text-white'
  }
  return classes[type] || classes.info
}

const iconFor = (type) => {
  const icons = {
    success: 'check_circle',
    error: 'error',
    warning: 'warning',
    info: 'info'
  }
  return icons[type] || icons.info
}

const addToast = ({ message, type, duration }) => {
  const id = nextId++
  toasts.value.push({ id, message, type, duration })
  
  setTimeout(() => {
    removeToast(id)
  }, duration || 5000)
}

const removeToast = (id) => {
  toasts.value = toasts.value.filter(t => t.id !== id)
}

const handleShowToast = (event) => {
  addToast(event.detail)
}

onMounted(() => {
  window.addEventListener('show-toast', handleShowToast)
})

onUnmounted(() => {
  window.removeEventListener('show-toast', handleShowToast)
})
</script>

<style scoped>
.toast-enter-active, .toast-leave-active {
  transition: all 0.3s ease;
}
.toast-enter-from, .toast-leave-to {
  transform: translateX(100%);
  opacity: 0;
}
</style>