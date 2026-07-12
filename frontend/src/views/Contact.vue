<template>
  <div class="space-y-10">
    <PageHero title="Contact & localisation" subtitle="Une équipe à votre écoute — Brazzaville, République du Congo." />

    <div class="grid lg:grid-cols-2 gap-8">
      <div class="space-y-6">
        <div class="sghi-card p-4 sm:p-4 sm:p-6">
          <h2 class="font-display text-xl font-bold text-sghi-ink mb-4">Nos coordonnées</h2>
          <ul class="space-y-4 text-sm">
            <li class="flex gap-3">
              <span class="material-symbols-outlined text-sghi-teal">location_on</span>
              <div>
                <p class="font-semibold text-sghi-ink">Adresse</p>
                <p class="text-sghi-muted">{{ adresse }}</p>
              </div>
            </li>
            <li class="flex gap-3">
              <span class="material-symbols-outlined text-sghi-teal">call</span>
              <div>
                <p class="font-semibold text-sghi-ink">Téléphone</p>
                <p class="text-sghi-muted">{{ telephone }}</p>
                <p class="text-xs text-sghi-sage mt-1">Urgences : 24h/24</p>
              </div>
            </li>
            <li class="flex gap-3">
              <span class="material-symbols-outlined text-sghi-teal">mail</span>
              <div>
                <p class="font-semibold text-sghi-ink">Email</p>
                <a :href="`mailto:${email}`" class="text-sghi-teal hover:underline">{{ email }}</a>
              </div>
            </li>
          </ul>
          <router-link to="/rendez-vous" class="sghi-btn-primary mt-6 inline-flex">
            <span class="material-symbols-outlined">calendar_month</span>
            Prendre rendez-vous
          </router-link>
        </div>

        <form class="sghi-card p-4 sm:p-4 sm:p-6 space-y-4" @submit.prevent="submit">
          <h2 class="font-display text-lg font-bold text-sghi-ink">Formulaire de contact</h2>
          <div>
            <label class="text-sm font-medium text-sghi-ink">Votre nom *</label>
            <input v-model="form.nom" required class="sghi-input mt-1" />
          </div>
          <div>
            <label class="text-sm font-medium text-sghi-ink">Téléphone *</label>
            <input v-model="form.telephone" required class="sghi-input mt-1" placeholder="+242 …" />
          </div>
          <div>
            <label class="text-sm font-medium text-sghi-ink">Email</label>
            <input v-model="form.email" type="email" class="sghi-input mt-1" />
          </div>
          <div>
            <label class="text-sm font-medium text-sghi-ink">Sujet *</label>
            <input v-model="form.sujet" required class="sghi-input mt-1" />
          </div>
          <div>
            <label class="text-sm font-medium text-sghi-ink">Message *</label>
            <textarea v-model="form.message" required rows="4" class="sghi-input mt-1"></textarea>
          </div>
          <button type="submit" class="sghi-btn-primary w-full" :disabled="sending">
            {{ sending ? 'Envoi…' : 'Envoyer le message' }}
          </button>
        </form>
      </div>

      <div class="sghi-card overflow-hidden p-0 min-h-[320px] lg:min-h-[520px]">
        <iframe
          :src="mapUrl"
          class="w-full h-full min-h-[320px] lg:min-h-[520px] border-0"
          loading="lazy"
          referrerpolicy="no-referrer-when-downgrade"
          title="Carte Google Maps — CHU Brazzaville"
        />
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, inject, computed, onMounted } from 'vue'
import PageHero from '../components/PageHero.vue'
import { getSettings, sendContactMessage } from '../api'
import { buildMapEmbedUrl } from '../utils/siteBranding'
import { notifySuccess, notifyError } from '../utils/notify'

const siteSettings = inject('siteSettings', ref({}))
const sending = ref(false)
const form = ref({ nom: '', telephone: '', email: '', sujet: '', message: '' })

const adresse = computed(() => siteSettings.value?.adresse_siege || 'Brazzaville, République du Congo')
const telephone = computed(() => siteSettings.value?.telephone_contact || '+242 …')
const email = computed(() => siteSettings.value?.email_contact || 'contact@sghi.local')
const mapUrl = computed(() => buildMapEmbedUrl(adresse.value))

const submit = async () => {
  sending.value = true
  try {
    const res = await sendContactMessage(form.value)
    if (res.success) {
      notifySuccess('Message envoyé — nous vous recontacterons rapidement.')
      form.value = { nom: '', telephone: '', email: '', sujet: '', message: '' }
    } else {
      notifyError(res.error || 'Erreur lors de l\'envoi')
    }
  } catch (e) {
    notifyError(e.error || 'Impossible d\'envoyer le message')
  } finally {
    sending.value = false
  }
}

onMounted(async () => {
  try {
    const s = await getSettings()
    siteSettings.value = { ...siteSettings.value, ...s }
  } catch (_) {}
})
</script>
