<template>
  <div class="space-y-6">
    <h2 class="text-2xl font-semibold text-sghi-ink dark:text-white">📊 Statistiques avancées</h2>
    
    <!-- Graphiques par rôle -->
    <div class="grid gap-6 md:grid-cols-2">
      <div v-for="(stat, role) in statsParRole" :key="role" class="sghi-card p-5">
        <template v-if="stat">
        <h3 class="font-semibold text-sghi-ink dark:text-white mb-3 flex items-center gap-2">
          <span class="material-symbols-outlined text-sghi-teal">analytics</span>
          {{ role }}
        </h3>
        <div class="h-48">
          <canvas :id="'chart-' + role"></canvas>
        </div>
        <div class="mt-3 grid grid-cols-2 gap-1 text-xs">
          <span class="text-sghi-muted dark:text-gray-400">👤 Utilisateurs</span>
          <span class="text-right font-medium text-sghi-ink dark:text-white">{{ stat.total_utilisateurs ?? 0 }}</span>
          <span class="text-sghi-muted dark:text-gray-400">📋 Consultations</span>
          <span class="text-right font-medium text-sghi-ink dark:text-white">{{ stat.nb_consultations_total ?? 0 }}</span>
          <span class="text-sghi-muted dark:text-gray-400">📅 Rendez-vous</span>
          <span class="text-right font-medium text-sghi-ink dark:text-white">{{ stat.nb_rdv_total ?? 0 }}</span>
        </div>
        </template>
        <p v-else class="text-sm text-sghi-muted py-8 text-center">Données indisponibles pour {{ role }}</p>
      </div>
    </div>

    <!-- Graphique en barres -->
    <div class="sghi-card p-5">
      <h3 class="font-semibold text-sghi-ink dark:text-white mb-3">
        📊 Évolution des consultations (6 mois)
      </h3>
      <div class="h-64">
        <canvas id="evolutionChart"></canvas>
      </div>
    </div>

    <!-- Graphiques circulaire + prévision -->
    <div class="grid gap-6 md:grid-cols-2">
      <div class="sghi-card p-5">
        <h3 class="font-semibold text-sghi-ink dark:text-white mb-3">
          🎯 Répartition par service
        </h3>
        <div class="h-56">
          <canvas id="pieChart"></canvas>
        </div>
      </div>
      <div class="sghi-card p-5">
        <h3 class="font-semibold text-sghi-ink dark:text-white mb-3">
          📈 Prévision 3 mois
        </h3>
        <div class="h-56">
          <canvas id="forecastChart"></canvas>
        </div>
        <div class="mt-3 grid grid-cols-3 gap-2 text-center text-sm">
          <div>
            <p class="text-sghi-muted dark:text-gray-400 text-xs">M+1</p>
            <p class="font-bold text-sghi-teal dark:text-teal-400">{{ forecast.nextMonth }}</p>
          </div>
          <div>
            <p class="text-sghi-muted dark:text-gray-400 text-xs">M+2</p>
            <p class="font-bold text-sghi-teal dark:text-teal-400">{{ forecast.secondMonth }}</p>
          </div>
          <div>
            <p class="text-sghi-muted dark:text-gray-400 text-xs">M+3</p>
            <p class="font-bold text-sghi-teal dark:text-teal-400">{{ forecast.thirdMonth }}</p>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, nextTick } from 'vue'
import { getStatistiquesRole } from '../api'
import Chart from 'chart.js/auto'

const statsParRole = ref({})
const forecast = ref({ nextMonth: 0, secondMonth: 0, thirdMonth: 0 })
const charts = ref({})

const roles = ['MEDECIN', 'PHARMACIEN', 'SECRETAIRE', 'INFIRMIER', 'LABORANTIN']

const loadStats = async () => {
  for (const role of roles) {
    try {
      const data = await getStatistiquesRole(role)
      statsParRole.value[role] = data
    } catch {
      statsParRole.value[role] = { total_utilisateurs: 0, nb_consultations_total: 0, nb_rdv_total: 0, nb_prescriptions_total: 0, nb_examens_total: 0 }
    }
  }
  initCharts()
}

const initCharts = () => {
  nextTick(() => {
    // Graphiques par rôle
    for (const [role, data] of Object.entries(statsParRole.value)) {
      if (!data) continue
      const canvas = document.getElementById('chart-' + role)
      if (!canvas) continue
      if (charts.value[role]) charts.value[role].destroy()
      
      charts.value[role] = new Chart(canvas, {
        type: 'doughnut',
        data: {
          labels: ['Consultations', 'Rendez-vous', 'Prescriptions'],
          datasets: [{
            data: [
              data.nb_consultations_total || 1,
              data.nb_rdv_total || 1,
              data.nb_prescriptions_total || 1
            ],
            backgroundColor: ['#0d5c52', '#14a892', '#7a9e8e'],
            borderWidth: 0
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              position: 'bottom',
              labels: { boxWidth: 10, font: { size: 9, color: getComputedStyle(document.documentElement).getPropertyValue('--sghi-ink') || '#0f1f1c' } }
            }
          }
        }
      })
    }

    // Évolution
    const evoCanvas = document.getElementById('evolutionChart')
    if (evoCanvas) {
      if (charts.value.evolution) charts.value.evolution.destroy()
      
      const historique = [12, 18, 15, 22, 20, 28]
      const mois = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin']
      
      charts.value.evolution = new Chart(evoCanvas, {
        type: 'bar',
        data: {
          labels: mois,
          datasets: [{
            label: 'Consultations',
            data: historique,
            backgroundColor: ['#0d5c52', '#14a892', '#7a9e8e', '#0d5c52', '#14a892', '#7a9e8e'],
            borderRadius: 6
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: { legend: { display: false } },
          scales: {
            y: {
              beginAtZero: true,
              ticks: { color: getComputedStyle(document.documentElement).getPropertyValue('--sghi-ink') || '#0f1f1c' }
            },
            x: {
              ticks: { color: getComputedStyle(document.documentElement).getPropertyValue('--sghi-ink') || '#0f1f1c' }
            }
          }
        }
      })
    }

    // Camembert
    const pieCanvas = document.getElementById('pieChart')
    if (pieCanvas) {
      if (charts.value.pie) charts.value.pie.destroy()
      
      const valeurs = []
      const labels = []
      for (const [role, data] of Object.entries(statsParRole.value)) {
        if (data) {
          valeurs.push(data.nb_consultations_total || 0)
          labels.push(role)
        }
      }
      
      charts.value.pie = new Chart(pieCanvas, {
        type: 'pie',
        data: {
          labels: labels,
          datasets: [{
            data: valeurs,
            backgroundColor: ['#0d5c52', '#14a892', '#7a9e8e', '#c4784a', '#4a5f5a'],
            borderWidth: 0
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              position: 'bottom',
              labels: { boxWidth: 12, font: { size: 10, color: getComputedStyle(document.documentElement).getPropertyValue('--sghi-ink') || '#0f1f1c' } }
            }
          }
        }
      })
    }

    // Prévision
    const forecastCanvas = document.getElementById('forecastChart')
    if (forecastCanvas) {
      if (charts.value.forecast) charts.value.forecast.destroy()
      
      const historique = [12, 18, 15, 22, 20, 28]
      const total = historique.reduce((a, b) => a + b, 0)
      const moyenne = total / historique.length
      forecast.value.nextMonth = Math.round(moyenne * 1.1)
      forecast.value.secondMonth = Math.round(moyenne * 1.15)
      forecast.value.thirdMonth = Math.round(moyenne * 1.2)
      
      const inkColor = getComputedStyle(document.documentElement).getPropertyValue('--sghi-ink') || '#0f1f1c'
      
      charts.value.forecast = new Chart(forecastCanvas, {
        type: 'line',
        data: {
          labels: ['M-3', 'M-2', 'M-1', 'Actuel', 'M+1', 'M+2', 'M+3'],
          datasets: [{
            label: 'Consultations',
            data: [...historique, forecast.value.nextMonth, forecast.value.secondMonth, forecast.value.thirdMonth],
            borderColor: '#0d5c52',
            backgroundColor: 'rgba(13, 92, 82, 0.1)',
            fill: true,
            tension: 0.3,
            pointBackgroundColor: ['#0d5c52', '#0d5c52', '#0d5c52', '#14a892', '#7a9e8e', '#7a9e8e', '#7a9e8e'],
            pointRadius: 5
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: { legend: { display: false } },
          scales: {
            y: {
              beginAtZero: true,
              ticks: { color: inkColor }
            },
            x: {
              ticks: { color: inkColor }
            }
          }
        }
      })
    }
  })
}

onMounted(async () => {
  await loadStats()
})
</script>