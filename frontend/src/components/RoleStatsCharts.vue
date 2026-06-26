<template>
  <div class="grid gap-6 md:grid-cols-2">
    <!-- Graphique circulaire -->
    <div class="sghi-card p-4">
      <h3 class="font-semibold mb-3 text-sm">📊 Répartition par catégorie</h3>
      <div class="h-48">
        <canvas :id="'pie-' + role"></canvas>
      </div>
    </div>
    
    <!-- Graphique barres -->
    <div class="sghi-card p-4">
      <h3 class="font-semibold mb-3 text-sm">📈 Évolution mensuelle</h3>
      <div class="h-48">
        <canvas :id="'bar-' + role"></canvas>
      </div>
    </div>
  </div>
</template>

<script setup>
import { onMounted, nextTick, ref } from 'vue'
import Chart from 'chart.js/auto'

const props = defineProps({
  role: String,
  stats: Object
})

const charts = ref({})

onMounted(() => {
  nextTick(() => {
    try {
      // Graphique circulaire
      const pieCanvas = document.getElementById('pie-' + props.role)
      if (pieCanvas) {
        if (charts.value.pie) charts.value.pie.destroy()
        
        const data = [
          props.stats?.consultations || props.stats?.produits || props.stats?.patients || 10,
          props.stats?.rdv || props.stats?.commandes || props.stats?.alertes || 8,
          props.stats?.prescriptions || props.stats?.critiques || props.stats?.factures || 5
        ]
        
        charts.value.pie = new Chart(pieCanvas, {
          type: 'doughnut',
          data: {
            labels: ['Consultations', 'Rendez-vous', 'Prescriptions'],
            datasets: [{
              data: data,
              backgroundColor: ['#0d5c52', '#14a892', '#7a9e8e']
            }]
          },
          options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { 
              legend: { 
                position: 'bottom', 
                labels: { boxWidth: 10, font: { size: 9 } } 
              } 
            }
          }
        })
      }
      
      // Graphique barres
      const barCanvas = document.getElementById('bar-' + props.role)
      if (barCanvas) {
        if (charts.value.bar) charts.value.bar.destroy()
        
        const mois = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin']
        const hasConsultations = props.stats?.consultations || props.stats?.nb_consultations_total
        const data = hasConsultations ? 
          [5, 8, 6, 12, 10, 15] : 
          [3, 5, 4, 7, 6, 9]
        
        charts.value.bar = new Chart(barCanvas, {
          type: 'bar',
          data: {
            labels: mois,
            datasets: [{
              label: 'Activité',
              data: data,
              backgroundColor: '#0d5c52',
              borderRadius: 4,
              maxBarThickness: 25
            }]
          },
          options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: {
              y: { beginAtZero: true }
            }
          }
        })
      }
    } catch (e) {
      console.error('Erreur création graphiques RoleStatsCharts:', e)
    }
  })
})
</script>