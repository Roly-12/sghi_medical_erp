import './style.css'
import { loadTheme } from './utils/theme'
import { createApp } from 'vue'
import App from './App.vue'
import router from './router'
import { initCsrf } from './api'

loadTheme()

initCsrf().then(() => {
  createApp(App).use(router).mount('#app')
})
