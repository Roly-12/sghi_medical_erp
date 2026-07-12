import { ref } from 'vue'

/**
 * Composable pour gérer le compteur de messages non lus
 * Utilisé dans HeaderBar pour afficher le nombre de messages
 * 
 * Usage:
 * import { unreadMessagesCount, incrementUnreadMessages, resetUnreadMessages } from './unreadMessages'
 * 
 * const count = unreadMessagesCount  // ref réactif
 * incrementUnreadMessages()           // +1
 * resetUnreadMessages()               // = 0
 */

export const unreadMessagesCount = ref(0)

/**
 * Incrémenter le compteur de messages non lus
 */
export function incrementUnreadMessages() {
  unreadMessagesCount.value += 1
}

/**
 * Réinitialiser le compteur à 0
 * Appelé quand l'utilisateur consulte ses messages
 */
export function resetUnreadMessages() {
  unreadMessagesCount.value = 0
}

/**
 * Définir une valeur spécifique
 */
export function setUnreadMessagesCount(count) {
  unreadMessagesCount.value = Math.max(0, count)
}

/**
 * Charger le nombre de messages non lus depuis le serveur (optionnel)
 * À appeler au chargement de l'app
 */
export async function loadUnreadMessagesFromServer(api) {
  try {
    // Si le backend expose un endpoint pour récupérer le nombre de messages non lus
    // const response = await api.getUnreadMessagesCount()
    // unreadMessagesCount.value = response.count || 0
    
    // Pour maintenant, on initialise à 0 et le backend envoie les updates via EventStream
    unreadMessagesCount.value = 0
  } catch (error) {
    console.error('Failed to load unread messages count:', error)
    unreadMessagesCount.value = 0
  }
}
