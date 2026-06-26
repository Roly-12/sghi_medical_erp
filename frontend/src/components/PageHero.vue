<template>
  <div class="rounded-2xl bg-gradient-to-br from-sghi-teal via-[#0a4a42] to-[#063830] text-white p-6 md:p-8 relative overflow-hidden">
    <div class="absolute inset-0 sghi-pattern opacity-[0.08]"></div>
    <div class="relative">
      <h2 class="font-display text-2xl md:text-3xl font-bold">{{ title }}</h2>
      <p v-if="subtitle" class="mt-2 text-white/75 text-sm md:text-base">{{ subtitle }}</p>
      <slot />
    </div>
  </div>
</template>

<script setup>
defineProps({
  title: { type: String, required: true },
  subtitle: { type: String, default: '' },
})
</script>
