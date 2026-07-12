<template>
  <div class="grid gap-6 md:grid-cols-2">
    <div class="sghi-card p-4">
      <h3 class="font-semibold mb-3 text-sm text-sghi-ink">Répartition</h3>
      <div v-if="hasPieData" class="h-48">
        <canvas :id="'pie-' + role"></canvas>
      </div>
      <p v-else class="h-48 flex items-center justify-center text-sm text-sghi-muted">Aucune donnée pour le moment</p>
    </div>

    <div class="sghi-card p-4">
      <h3 class="font-semibold mb-3 text-sm text-sghi-ink">Activité ce mois</h3>
      <div v-if="hasBarData" class="h-48">
        <canvas :id="'bar-' + role"></canvas>
      </div>
      <p v-else class="h-48 flex items-center justify-center text-sm text-sghi-muted">Aucune activité ce mois</p>
    </div>
  </div>
</template>

<script setup>
import { onMounted, nextTick, ref, computed } from 'vue'
import Chart from 'chart.js/auto'

const props = defineProps({
  role: String,
  stats: { type: Object, default: () => ({}) },
})

const charts = ref({})

const pieSeries = computed(() => {
  const s = props.stats || {}
  if (props.role === 'LABORANTIN' || props.role === 'BIOLOGISTE') {
    return {
      labels: ['En attente', 'En cours', 'Terminés'],
      data: [
        s.en_attente ?? s.pending_samples ?? 0,
        s.en_cours ?? s.in_progress ?? 0,
        s.termines ?? s.completed ?? 0,
      ],
    }
  }
  return {
    labels: ['Consultations', 'Rendez-vous', 'Prescriptions / Examens'],
    data: [
      s.nb_consultations_total ?? s.nb_consultations ?? s.consultations ?? 0,
      s.nb_rdv_total ?? s.nb_rdv ?? s.rdv ?? 0,
      s.nb_prescriptions_total ?? s.nb_prescriptions ?? s.nb_examens_total ?? s.nb_examens ?? 0,
    ],
  }
})

const barSeries = computed(() => {
  const s = props.stats || {}
  return {
    labels: ['Consultations', 'Rendez-vous', 'Examens'],
    data: [
      s.nb_consultations_ce_mois ?? 0,
      s.nb_rdv_ce_mois ?? 0,
      s.nb_examens_ce_mois ?? s.nb_prescriptions_ce_mois ?? 0,
    ],
  }
})

const hasPieData = computed(() => pieSeries.value.data.some((v) => v > 0))
const hasBarData = computed(() => barSeries.value.data.some((v) => v > 0))

const renderCharts = () => {
  const pieCanvas = document.getElementById('pie-' + props.role)
  if (pieCanvas && hasPieData.value) {
    if (charts.value.pie) charts.value.pie.destroy()
    charts.value.pie = new Chart(pieCanvas, {
      type: 'doughnut',
      data: {
        labels: pieSeries.value.labels,
        datasets: [{
          data: pieSeries.value.data,
          backgroundColor: ['#0d5c52', '#14a892', '#78716c'],
        }],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: { legend: { position: 'bottom', labels: { boxWidth: 10, font: { size: 9 } } } },
      },
    })
  }

  const barCanvas = document.getElementById('bar-' + props.role)
  if (barCanvas && hasBarData.value) {
    if (charts.value.bar) charts.value.bar.destroy()
    charts.value.bar = new Chart(barCanvas, {
      type: 'bar',
      data: {
        labels: barSeries.value.labels,
        datasets: [{
          label: 'Ce mois',
          data: barSeries.value.data,
          backgroundColor: '#0d5c52',
          borderRadius: 4,
          maxBarThickness: 25,
        }],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: { legend: { display: false } },
        scales: { y: { beginAtZero: true, ticks: { precision: 0 } } },
      },
    })
  }
}

onMounted(() => {
  nextTick(renderCharts)
})
</script>
