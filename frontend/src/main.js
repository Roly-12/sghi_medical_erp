import './style.css'
import { loadTheme } from './utils/theme'
import { createApp } from 'vue'
import App from './App.vue'
import router from './router'
import { warmupApi, initCsrf } from './api'

loadTheme()

warmupApi()
  .then(() => initCsrf())
  .catch(() => {})
  .finally(() => {
    createApp(App).use(router).mount('#app')
  })
