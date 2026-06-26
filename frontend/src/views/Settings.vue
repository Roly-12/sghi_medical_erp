<template>
  <div class="space-y-6">
    <div class="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
      <div>
        <h2 class="text-2xl font-semibold text-slate-900">Paramètres</h2>
        <p class="text-sm text-slate-500">Logo, nom et informations de l'établissement</p>
      </div>
      <button v-if="editing" @click="save" class="rounded-xl bg-indigo-600 px-4 py-2 text-white">Enregistrer</button>
      <button v-else @click="editing = true" class="rounded-xl border px-4 py-2">Modifier</button>
    </div>

    <div class="grid gap-4 lg:grid-cols-2">
      <div class="rounded-3xl border border-slate-200 bg-white p-6 shadow-sm">
        <h3 class="mb-4 text-lg font-semibold">Logo de l'établissement</h3>
        <div class="flex items-center gap-4 mb-4">
          <img v-if="previewLogo" :src="previewLogo" class="h-28 w-28 rounded-2xl object-contain border-2 border-sghi-border bg-white p-2 shadow-sm" alt="Logo" />
          <div v-else class="h-28 w-28 rounded-2xl border-2 border-dashed border-slate-200 flex items-center justify-center text-slate-400 text-xs text-center px-2">Aucun logo</div>
          <div>
            <p class="text-sm text-gray-600">Affiché en haut à gauche de l'application</p>
            <input type="file" accept="image/*" @change="onLogoChange" class="mt-2 text-sm" />
          </div>
        </div>
        <button v-if="logoFile" @click="uploadLogoOnly" class="rounded-lg bg-green-600 px-4 py-2 text-white text-sm">
          Téléverser le logo
        </button>
      </div>

      <div class="rounded-3xl border border-slate-200 bg-white p-6 shadow-sm">
        <h3 class="mb-4 text-lg font-semibold">Informations</h3>
        <div class="space-y-4 text-sm">
          <div>
            <label class="font-semibold text-slate-800">Nom du site</label>
            <input v-if="editing" v-model="form.nom_site" class="mt-1 w-full rounded-lg border px-3 py-2" />
            <p v-else>{{ config.nom_site }}</p>
          </div>
          <div>
            <label class="font-semibold text-slate-800">Adresse</label>
            <input v-if="editing" v-model="form.adresse_siege" class="mt-1 w-full rounded-lg border px-3 py-2" />
            <p v-else>{{ config.adresse_siege }}</p>
          </div>
          <div>
            <label class="font-semibold text-slate-800">Téléphone</label>
            <input v-if="editing" v-model="form.telephone_contact" class="mt-1 w-full rounded-lg border px-3 py-2" />
            <p v-else>{{ config.telephone_contact }}</p>
          </div>
          <div>
            <label class="font-semibold text-slate-800">Email contact</label>
            <input v-if="editing" v-model="form.email_contact" class="mt-1 w-full rounded-lg border px-3 py-2" />
            <p v-else>{{ config.email_contact }}</p>
          </div>
          <div>
            <label class="font-semibold text-slate-800">Couleur primaire</label>
            <input v-if="editing" v-model="form.couleur_primaire" type="color" class="mt-1 h-10 w-full rounded-lg border" />
            <p v-else>{{ config.couleur_primaire }}</p>
          </div>
          <div>
            <label class="font-semibold text-slate-800">Pied de page</label>
            <input v-if="editing" v-model="form.footer_texte" class="mt-1 w-full rounded-lg border px-3 py-2" />
            <p v-else>{{ config.footer_texte }}</p>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, inject } from 'vue'
import { getSettings, updateSettings, uploadLogo } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'
import { resolveLogoUrl, applySiteTheme } from '../utils/siteBranding'

const reloadSiteSettings = inject('reloadSiteSettings', () => {})
const config = ref({})
const form = ref({})
const editing = ref(false)
const logoFile = ref(null)

const previewLogo = computed(() => {
  if (logoFile.value) return URL.createObjectURL(logoFile.value)
  return resolveLogoUrl(config.value.logo_url)
})

const load = async () => {
  config.value = await getSettings()
  form.value = { ...config.value }
}

const onLogoChange = (e) => {
  logoFile.value = e.target.files?.[0] || null
}

const uploadLogoOnly = async () => {
  if (!logoFile.value) return
  const res = await uploadLogo(logoFile.value)
  if (res.success) {
    notifySuccess('Logo mis à jour')
    logoFile.value = null
    await load()
    await reloadSiteSettings()
    window.dispatchEvent(new Event('site-settings-updated'))
  } else {
    notifyError(res.error || 'Erreur upload')
  }
}

const save = async () => {
  await updateSettings({
    nom_site: form.value.nom_site,
    email_contact: form.value.email_contact,
    telephone_contact: form.value.telephone_contact,
    adresse_siege: form.value.adresse_siege,
    footer_texte: form.value.footer_texte,
    couleur_primaire: form.value.couleur_primaire,
  })
  if (logoFile.value) await uploadLogoOnly()
  editing.value = false
  await load()
  applySiteTheme(config.value)
  await reloadSiteSettings()
  window.dispatchEvent(new Event('site-settings-updated'))
}

onMounted(load)
</script>
