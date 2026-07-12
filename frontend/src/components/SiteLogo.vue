<template>
  <div class="flex items-center gap-2" :class="containerClass">
    <div v-if="logoUrl" class="flex items-center gap-2">
      <img :src="logoUrl" :alt="siteName" :class="imageClass" />
      <span v-if="showText" class="font-display font-bold" :class="textClass">
        {{ siteName }}
      </span>
    </div>
    <div v-else class="flex items-center gap-2">
      <div class="flex items-center justify-center rounded-lg bg-sghi-teal text-white" :class="iconClass">
        <span class="material-symbols-outlined">health_and_safety</span>
      </div>
      <span v-if="showText" class="font-display font-bold" :class="textClass">
        {{ siteName }}
      </span>
    </div>
  </div>
</template>

<script setup>
import { computed, inject, ref } from 'vue'
import { resolveLogoUrl } from '../utils/siteBranding'

const props = defineProps({
  size: { type: String, default: 'md' },
  /** default = fond clair (texte noir) ; on-dark = fond foncé/teal (texte blanc) */
  variant: { type: String, default: 'default' },
  showText: { type: Boolean, default: true },
})

const siteSettings = inject('siteSettings', ref({ nom_site: 'SGHI Medical', logo_url: null }))
const siteName = computed(() => siteSettings.value?.nom_site || 'SGHI Medical')
const logoUrl = computed(() => resolveLogoUrl(siteSettings.value?.logo_url))

const sizes = {
  sm: { icon: 'w-8 h-8 text-lg', text: 'text-sm', image: 'h-6' },
  md: { icon: 'w-10 h-10 text-xl', text: 'text-base', image: 'h-8' },
  lg: { icon: 'w-12 h-12 text-2xl', text: 'text-xl', image: 'h-10' },
}

const iconClass = computed(() => sizes[props.size]?.icon || sizes.md.icon)
const textClass = computed(() => {
  const base = sizes[props.size]?.text || sizes.md.text
  return props.variant === 'on-dark'
    ? `${base} text-white`
    : `${base} text-sghi-ink`
})
const imageClass = computed(() => sizes[props.size]?.image || sizes.md.image)
const containerClass = computed(() => '')
</script>
