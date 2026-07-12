// frontend/src/utils/notify.js
// ✅ Toasts positionnés en bas à droite de l'écran.
// ✅ Gestion des notifications avec état réactif

import { reactive } from 'vue'

// ========== ÉTAT RÉACTIF ==========
export const notifyState = reactive({
  toasts: [],
  confirm: null,
})

// ========== TOASTS ==========
let toastId = 0

export function showToast(message, type = 'success', duration = 3500) {
  const id = ++toastId
  const toast = {
    id,
    message,
    type,
    icon: getIcon(type),
    duration,
  }
  
  notifyState.toasts.push(toast)
  
  // Suppression automatique
  setTimeout(() => {
    dismissToast(id)
  }, duration)
  
  return id
}

function getIcon(type) {
  const icons = {
    success: 'check_circle',
    error: 'error',
    warning: 'warning',
    info: 'info',
  }
  return icons[type] || 'info'
}

export function dismissToast(id) {
  const index = notifyState.toasts.findIndex(t => t.id === id)
  if (index !== -1) {
    notifyState.toasts.splice(index, 1)
  }
}

export function dismissAllToasts() {
  notifyState.toasts = []
}

// ========== FONCTIONS RACCOURCIES ==========
export function notifySuccess(message, duration = 3500) {
  return showToast(message, 'success', duration)
}

export function notifyError(message, duration = 3500) {
  return showToast(message, 'error', duration)
}

export function notifyWarning(message, duration = 3500) {
  return showToast(message, 'warning', duration)
}

export function notifyInfo(message, duration = 3500) {
  return showToast(message, 'info', duration)
}

// ========== CONFIRMATION (Modal) ==========
// confirmAction({ title, message, ... }) ou confirmAction('message', { title, ... })
export function confirmAction(messageOrOptions, maybeOptions) {
  const options = typeof messageOrOptions === 'string'
    ? { ...maybeOptions, message: messageOrOptions }
    : (messageOrOptions || {})

  return new Promise((resolve) => {
    notifyState.confirm = {
      title: options.title || 'Confirmation',
      message: options.message || 'Êtes-vous sûr ?',
      confirmLabel: options.confirmLabel || 'Confirmer',
      cancelLabel: options.cancelLabel || 'Annuler',
      variant: options.variant || 'default', // 'danger' | 'default'
      resolve,
    }
  })
}

export function resolveConfirm(value) {
  if (notifyState.confirm) {
    notifyState.confirm.resolve(value)
    notifyState.confirm = null
  }
}

export default {
  showToast,
  dismissToast,
  dismissAllToasts,
  notifySuccess,
  notifyError,
  notifyWarning,
  notifyInfo,
  confirmAction,
}