import { onMounted, onUnmounted } from 'vue'

/**
 * Composable pour gérer l'EventStream (Server-Sent Events) avec le backend
 * Permet de recevoir des notifications et messages en temps réel
 * 
 * Usage:
 * useEventStream({
 *   onMessage: (data) => { console.log('New message:', data) },
 *   onNotification: (data) => { console.log('Notification:', data) }
 * })
 */
export function useEventStream({ onMessage, onNotification, onRdv } = {}) {
  let eventSource = null
  let retryTimer = null
  let retryDelayMs = 3000
  const maxRetryDelayMs = 30000

  const clearRetry = () => {
    if (retryTimer) {
      clearTimeout(retryTimer)
      retryTimer = null
    }
  }

  const scheduleReconnect = () => {
    clearRetry()
    retryTimer = setTimeout(() => {
      connect()
      retryDelayMs = Math.min(retryDelayMs * 2, maxRetryDelayMs)
    }, retryDelayMs)
  }

  const connect = () => {
    try {
      const token = localStorage.getItem('access_token')
      const isAuthenticated = localStorage.getItem('isAuthenticated') === 'true'
      if (!isAuthenticated || !token) {
        disconnect()
        return
      }

      const apiRoot = (import.meta.env.VITE_API_BASE_URL || '').replace(/\/$/, '')
      const streamOrigin = apiRoot || window.location.origin
      const url = new URL('/api/v1/events/stream', streamOrigin)
      url.searchParams.append('token', token)

      eventSource = new EventSource(url)

      eventSource.onopen = () => {
        retryDelayMs = 3000
      }

      // Event: nouveau message
      if (onMessage) {
        eventSource.addEventListener('message', (event) => {
          try {
            const data = JSON.parse(event.data)
            onMessage(data)
          } catch (e) {
            console.error('Failed to parse message event:', e)
          }
        })
      }

      // Event: notification (statut RDV, etc.)
      if (onNotification) {
        eventSource.addEventListener('notification', (event) => {
          try {
            const data = JSON.parse(event.data)
            onNotification(data)
          } catch (e) {
            console.error('Failed to parse notification event:', e)
          }
        })
      }

      // Event: rendez-vous (création / modification)
      if (onRdv) {
        eventSource.addEventListener('rdv', (event) => {
          try {
            const data = JSON.parse(event.data)
            onRdv(data)
          } catch (e) {
            console.error('Failed to parse rdv event:', e)
          }
        })
      }

      // Event: keepalive (heartbeat)
      eventSource.addEventListener('keepalive', () => {
        // Heartbeat du serveur, on ignore
      })

      // Erreur de connexion : backoff si le backend est arrêté (évite le spam proxy Vite).
      eventSource.onerror = () => {
        const authStillPresent = localStorage.getItem('isAuthenticated') === 'true' && Boolean(localStorage.getItem('access_token'))
        if (!authStillPresent) {
          disconnect()
          return
        }
        disconnect()
        scheduleReconnect()
      }
    } catch (error) {
      console.error('Failed to connect to EventStream:', error)
      scheduleReconnect()
    }
  }

  const disconnect = () => {
    clearRetry()
    if (eventSource) {
      eventSource.close()
      eventSource = null
    }
  }

  // Connecter au montage du composant
  onMounted(() => {
    connect()
  })

  // Déconnecter au démontage
  onUnmounted(() => {
    disconnect()
  })

  return {
    disconnect,
    reconnect: () => {
      disconnect()
      connect()
    }
  }
}
