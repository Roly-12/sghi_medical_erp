<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold">Statistiques avancées</h2>
    
    <!-- Graphiques circulaires par service -->
    <div class="grid gap-6 md:grid-cols-2 lg:grid-cols-3">
      <div v-for="(stat, role) in statsParRole" :key="role" class="sghi-card p-5">
        <h3 class="font-semibold text-sghi-ink">{{ role }}</h3>
        <div class="mt-3 flex items-center justify-center">
          <canvas :id="'chart-' + role" class="max-h-48"></canvas>
        </div>
        <div class="mt-3 grid grid-cols-2 gap-1 text-xs">
          <span class="text-sghi-muted">Consultations</span>
          <span class="text-right font-medium">{{ stat.nb_consultations_total }}</span>
          <span class="text-sghi-muted">Rendez-vous</span>
          <span class="text-right font-medium">{{ stat.nb_rdv_total }}</span>
          <span class="text-sghi-muted">Prescriptions</span>
          <span class="text-right font-medium">{{ stat.nb_prescriptions_total }}</span>
          <span class="text-sghi-muted">Factures</span>
          <span class="text-right font-medium">{{ formatFCFA(stat.total_factures) }}</span>
        </div>
      </div>
    </div>

    <!-- Courbes de prévision 3 mois -->
    <div class="sghi-card p-5">
      <h3 class="font-semibold text-sghi-ink">Prévision 3 mois</h3>
      <canvas id="forecastChart" class="max-h-64 w-full"></canvas>
      <div class="mt-4 grid grid-cols-3 gap-4 text-sm">
        <div class="text-center">
          <p class="text-sghi-muted">Mois 1</p>
          <p class="font-bold">{{ forecast.nextMonth }} consultations</p>
        </div>
        <div class="text-center">
          <p class="text-sghi-muted">Mois 2</p>
          <p class="font-bold">{{ forecast.secondMonth }} consultations</p>
        </div>
        <div class="text-center">
          <p class="text-sghi-muted">Mois 3</p>
          <p class="font-bold">{{ forecast.thirdMonth }} consultations</p>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, nextTick } from 'vue'
import { getStatistiquesRole } from '../api'
import { formatFCFA } from '../utils/money'
import Chart from 'chart.js/auto'

const statsParRole = ref({})
const forecast = ref({ nextMonth: 0, secondMonth: 0, thirdMonth: 0 })

const roles = ['MEDECIN', 'PHARMACIEN', 'SECRETAIRE', 'INFIRMIER', 'LABORANTIN']

const loadStats = async () => {
  for (const role of roles) {
    try {
      const data = await getStatistiquesRole(role)
      statsParRole.value[role] = data
    } catch { statsParRole.value[role] = null }
  }
}

const initCharts = async () => {
  await nextTick()
  
  // Graphiques circulaires par rôle
  for (const [role, data] of Object.entries(statsParRole.value)) {
    if (!data) continue
    const canvas = document.getElementById('chart-' + role)
    if (!canvas) continue
    
    new Chart(canvas, {
      type: 'doughnut',
      data: {
        labels: ['Consultations', 'Rendez-vous', 'Prescriptions'],
        datasets: [{
          data: [data.nb_consultations_total || 0, data.nb_rdv_total || 0, data.nb_prescriptions_total || 0],
          backgroundColor: ['#0d5c52', '#14a892', '#7a9e8e'],
          borderWidth: 0
        }]
      },
      options: {
        responsive: true,
        plugins: { legend: { position: 'bottom', labels: { boxWidth: 10, font: { size: 9 } } } }
      }
    })
  }
  
  // Courbe de prévision
  const chartCanvas = document.getElementById('forecastChart')
  if (chartCanvas) {
    const historique = [12, 18, 15, 22, 20, 28]
    const total = historique.reduce((a, b) => a + b, 0)
    const moyenne = total / historique.length
    forecast.value.nextMonth = Math.round(moyenne * 1.1)
    forecast.value.secondMonth = Math.round(moyenne * 1.15)
    forecast.value.thirdMonth = Math.round(moyenne * 1.2)
    
    new Chart(chartCanvas, {
      type: 'line',
      data: {
        labels: ['M-3', 'M-2', 'M-1', 'Mois actuel', 'M+1', 'M+2', 'M+3'],
        datasets: [{
          label: 'Consultations',
          data: [...historique, forecast.value.nextMonth, forecast.value.secondMonth, forecast.value.thirdMonth],
          borderColor: '#0d5c52',
          backgroundColor: 'rgba(13, 92, 82, 0.1)',
          fill: true,
          tension: 0.3,
          pointBackgroundColor: ['#0d5c52', '#0d5c52', '#0d5c52', '#14a892', '#7a9e8e', '#7a9e8e', '#7a9e8e']
        }]
      },
      options: {
        responsive: true,
        plugins: { legend: { position: 'top' } }
      }
    })
  }
}

onMounted(async () => {
  await loadStats()
  await initCharts()
})
</script>