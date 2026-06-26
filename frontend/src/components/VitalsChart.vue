<template>
  <div class="rounded-xl border border-slate-100 bg-slate-50/50 p-4">
    <p v-if="!labels.length" class="text-sm text-slate-500 text-center py-6">Aucune mesure à afficher</p>
    <svg v-else :viewBox="`0 0 ${width} ${height}`" class="w-full h-48" role="img" :aria-label="title">
      <text :x="8" :y="14" class="fill-slate-600 text-[10px] font-semibold">{{ title }}</text>
      <polyline
        :points="polyline"
        fill="none"
        stroke="currentColor"
        stroke-width="2"
        class="text-sghi-teal"
      />
      <circle
        v-for="(pt, i) in pointCoords"
        :key="i"
        :cx="pt.x"
        :cy="pt.y"
        r="3"
        class="fill-sghi-teal"
      />
    </svg>
    <div v-if="labels.length" class="flex justify-between text-[10px] text-slate-400 mt-2 px-1">
      <span>{{ labels[0] }}</span>
      <span>{{ labels[labels.length - 1] }}</span>
    </div>
  </div>
</template>

<script setup>
import { computed } from 'vue'

const props = defineProps({
  title: { type: String, default: 'Courbe' },
  labels: { type: Array, default: () => [] },
  values: { type: Array, default: () => [] },
})

const width = 400
const height = 120
const padding = { top: 24, right: 12, bottom: 12, left: 12 }

const numeric = computed(() =>
  props.values.map((v) => (v == null || v === '' ? null : Number(v))).filter((v) => v != null && !Number.isNaN(v))
)

const polyline = computed(() => {
  const vals = props.values.map((v) => (v == null ? null : Number(v)))
  const valid = vals.filter((v) => v != null && !Number.isNaN(v))
  if (!valid.length) return ''
  const min = Math.min(...valid)
  const max = Math.max(...valid)
  const range = max - min || 1
  const innerW = width - padding.left - padding.right
  const innerH = height - padding.top - padding.bottom
  let idx = 0
  return vals
    .map((v, i) => {
      if (v == null || Number.isNaN(v)) return null
      const x = padding.left + (i / Math.max(vals.length - 1, 1)) * innerW
      const y = padding.top + innerH - ((v - min) / range) * innerH
      idx += 1
      return `${x},${y}`
    })
    .filter(Boolean)
    .join(' ')
})

const pointCoords = computed(() => {
  const parts = polyline.value.split(' ').filter(Boolean)
  return parts.map((p) => {
    const [x, y] = p.split(',').map(Number)
    return { x, y }
  })
})
</script>
