<template>
  <!-- Toasts -->
  <div class="fixed bottom-4 right-4 z-[100] flex flex-col gap-3 max-w-sm w-full pointer-events-none">
    <TransitionGroup name="toast">
      <div
        v-for="t in notifyState.toasts"
        :key="t.id"
        :class="toastClass(t.type)"
        class="pointer-events-auto flex items-start gap-3 px-4 py-3 rounded-2xl shadow-lg border backdrop-blur-sm"
        role="alert"
      >
        <span class="material-symbols-outlined text-xl shrink-0 mt-0.5">{{ t.icon }}</span>
        <p class="text-sm font-medium flex-1 leading-snug">{{ t.message }}</p>
        <button
          type="button"
          @click="dismissToast(t.id)"
          class="shrink-0 opacity-60 hover:opacity-100 transition"
          aria-label="Fermer"
        >
          <span class="material-symbols-outlined text-lg">close</span>
        </button>
      </div>
    </TransitionGroup>
  </div>

  <!-- Dialog de confirmation -->
  <Teleport to="body">
    <Transition name="fade">
      <div
        v-if="notifyState.confirm"
        class="fixed inset-0 z-[110] flex items-center justify-center p-4 bg-slate-900/50 backdrop-blur-sm"
        @click.self="resolveConfirm(false)"
      >
        <div class="bg-white rounded-2xl shadow-2xl w-full max-w-md overflow-hidden animate-scale-in">
          <div class="px-6 pt-6 pb-4">
            <div class="flex items-center gap-3 mb-3">
              <div
                :class="confirmIconBg"
                class="w-11 h-11 rounded-xl flex items-center justify-center shrink-0"
              >
                <span class="material-symbols-outlined text-xl">{{ confirmIcon }}</span>
              </div>
              <h3 class="text-lg font-bold text-slate-900">{{ notifyState.confirm.title }}</h3>
            </div>
            <p class="text-sm text-slate-600 leading-relaxed pl-14">{{ notifyState.confirm.message }}</p>
          </div>
          <div class="flex gap-2 justify-end px-6 py-4 bg-slate-50 border-t border-slate-100">
            <button
              type="button"
              @click="resolveConfirm(false)"
              class="px-4 py-2.5 rounded-xl text-sm font-semibold text-slate-600 hover:bg-slate-200 transition"
            >
              {{ notifyState.confirm.cancelLabel }}
            </button>
            <button
              type="button"
              @click="resolveConfirm(true)"
              :class="confirmBtnClass"
              class="px-4 py-2.5 rounded-xl text-sm font-semibold text-white transition"
            >
              {{ notifyState.confirm.confirmLabel }}
            </button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<script setup>
import { computed } from 'vue'
import { notifyState, dismissToast, resolveConfirm } from '../utils/notify'

const toastClass = (type) => ({
  success: 'bg-emerald-50 border-emerald-200 text-emerald-900',
  error: 'bg-red-50 border-red-200 text-red-900',
  warning: 'bg-amber-50 border-amber-200 text-amber-900',
  info: 'bg-sky-50 border-sky-200 text-sky-900',
}[type] || 'bg-slate-50 border-slate-200 text-slate-900')

const confirmIcon = computed(() =>
  notifyState.confirm?.variant === 'danger' ? 'warning' : 'help'
)

const confirmIconBg = computed(() =>
  notifyState.confirm?.variant === 'danger'
    ? 'bg-red-100 text-red-600'
    : 'bg-indigo-100 text-indigo-600'
)

const confirmBtnClass = computed(() =>
  notifyState.confirm?.variant === 'danger'
    ? 'bg-red-600 hover:bg-red-700'
    : 'bg-indigo-600 hover:bg-indigo-700'
)
</script>

<style scoped>
.toast-enter-active,
.toast-leave-active {
  transition: all 0.3s ease;
}
.toast-enter-from {
  opacity: 0;
  transform: translateX(1.5rem);
}
.toast-leave-to {
  opacity: 0;
  transform: translateX(1.5rem) scale(0.95);
}
.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.2s ease;
}
.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}
@keyframes scale-in {
  from { transform: scale(0.95); opacity: 0; }
  to { transform: scale(1); opacity: 1; }
}
.animate-scale-in {
  animation: scale-in 0.2s ease-out;
}
</style>