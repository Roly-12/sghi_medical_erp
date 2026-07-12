<template>
  <div class="sghi-password-field relative">
    <input
      :id="inputId"
      :type="visible ? 'text' : 'password'"
      :value="modelValue"
      :class="inputClass"
      v-bind="inputAttrs"
      @input="$emit('update:modelValue', $event.target.value)"
    />
    <button
      type="button"
      class="sghi-password-toggle"
      :aria-label="visible ? 'Masquer le mot de passe' : 'Afficher le mot de passe'"
      :aria-pressed="visible"
      tabindex="-1"
      @click="visible = !visible"
    >
      <span class="material-symbols-outlined text-lg">{{ visible ? 'visibility_off' : 'visibility' }}</span>
    </button>
  </div>
</template>

<script setup>
import { computed, ref, useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })

const props = defineProps({
  modelValue: { type: String, default: '' },
  inputClass: { type: String, default: 'sghi-input w-full' },
})

defineEmits(['update:modelValue'])

const attrs = useAttrs()
const visible = ref(false)

const inputId = computed(() => attrs.id)
const inputAttrs = computed(() => {
  const { id, class: _c, ...rest } = attrs
  return rest
})
</script>
