<template>
  <div class="space-y-6">
    <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
      <div>
        <h2 class="sghi-title-responsive text-slate-900">Commandes pharmacie patients</h2>
        <p class="text-sm text-slate-500">Confirmer ou annuler les commandes en ligne — la facturation se fait ensuite</p>
      </div>
      <select v-model="filterStatut" class="border rounded-xl px-4 py-2 text-sm">
        <option value="">Tous les statuts</option>
        <option value="EN_ATTENTE">En attente</option>
        <option value="CONFIRME">Confirmées</option>
        <option value="FACTUREE">Facturées</option>
        <option value="ANNULE">Annulées</option>
      </select>
    </div>

    <div v-if="loading" class="text-center py-12 text-slate-400">Chargement...</div>
    <div v-else class="space-y-4">
      <article
        v-for="c in filtered"
        :key="c.id"
        class="bg-white rounded-2xl border border-slate-100 shadow-sm p-5"
      >
        <div class="flex flex-col lg:flex-row lg:items-start justify-between gap-4">
          <div>
            <p class="font-semibold text-lg">Commande #{{ c.id }} — {{ c.patient }}</p>
            <p class="text-sm text-slate-500">{{ formatDate(c.created_at) }}</p>
            <ul class="mt-3 text-sm text-slate-600 space-y-1">
              <li v-for="(l, i) in c.lignes" :key="i">
                {{ l.produit }} × {{ l.quantite }}
                <span class="text-slate-400">— {{ formatMoney(l.sous_total) }}</span>
              </li>
            </ul>
            <p class="mt-2 font-semibold text-indigo-700">Total : {{ formatMoney(c.montant_total) }}</p>
            <p v-if="c.motif_annulation" class="mt-2 text-sm text-red-600 bg-red-50 rounded-lg px-3 py-2">
              Motif d'annulation : {{ c.motif_annulation }}
            </p>
            <p v-if="c.numero_facture" class="mt-2 text-sm text-sky-700">
              Facture : {{ c.numero_facture }}
            </p>
          </div>
          <span :class="badgeClass(c.statut)" class="self-start px-3 py-1 rounded-full text-xs font-bold uppercase">
            {{ statutLabel(c.statut) }}
          </span>
        </div>

        <div v-if="c.statut === 'EN_ATTENTE'" class="mt-4 flex flex-wrap gap-2 border-t pt-4">
          <button
            @click="confirmer(c.id)"
            :disabled="busyId === c.id"
            class="inline-flex items-center gap-1 px-3 py-2 rounded-xl bg-green-600 text-white text-sm font-semibold disabled:opacity-50"
          >
            <span class="material-symbols-outlined text-base">check_circle</span> Confirmer
          </button>
          <button
            @click="openAnnule(c)"
            :disabled="busyId === c.id"
            class="inline-flex items-center gap-1 px-3 py-2 rounded-xl bg-red-50 text-red-700 border border-red-200 text-sm font-semibold"
          >
            <span class="material-symbols-outlined text-base">cancel</span> Annuler
          </button>
        </div>
      </article>
      <p v-if="!filtered.length" class="text-center py-12 text-slate-400">Aucune commande</p>
    </div>

    <!-- Modal annulation -->
    <div v-if="annuleModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4" @click.self="annuleModal = null">
      <div class="bg-white rounded-2xl p-6 w-full max-w-md shadow-xl">
        <h3 class="font-semibold text-lg mb-2">Annuler la commande #{{ annuleModal.id }}</h3>
        <p class="text-sm text-slate-500 mb-4">{{ annuleModal.patient }}</p>
        <label class="block text-sm font-medium mb-1">Explication pour le patient *</label>
        <textarea
          v-model="motifAnnulation"
          rows="4"
          class="w-full border rounded-xl px-4 py-3 mb-4 text-sm"
          placeholder="Ex : produit en rupture, ordonnance obligatoire..."
        />
        <div class="flex flex-wrap gap-2 justify-end">
          <button @click="annuleModal = null" class="px-4 py-2 border rounded-xl">Fermer</button>
          <button @click="submitAnnule" :disabled="!motifAnnulation.trim() || busyId" class="px-4 py-2 bg-red-600 text-white rounded-xl font-semibold">
            Confirmer l'annulation
          </button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { getCommandesPharmacie, confirmerCommandePharmacie, annulerCommandePharmacie } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'
import { formatFCFA } from '../utils/money'

const commandes = ref([])
const loading = ref(true)
const busyId = ref(null)
const filterStatut = ref('')
const annuleModal = ref(null)
const motifAnnulation = ref('')

const filtered = computed(() =>
  filterStatut.value ? commandes.value.filter(c => c.statut === filterStatut.value) : commandes.value
)

const statutLabel = (s) => ({
  EN_ATTENTE: 'En attente', CONFIRME: 'Confirmée', FACTUREE: 'Facturée',
  LIVREE: 'Livrée', ANNULE: 'Annulée',
}[s] || s)

const badgeClass = (s) => ({
  EN_ATTENTE: 'bg-amber-100 text-amber-800',
  CONFIRME: 'bg-green-100 text-green-800',
  FACTUREE: 'bg-sky-100 text-sky-800',
  ANNULE: 'bg-red-100 text-red-800',
  LIVREE: 'bg-slate-100 text-slate-600',
}[s] || 'bg-slate-100')

const formatDate = (d) => d ? new Date(d).toLocaleString('fr-FR', { dateStyle: 'medium', timeStyle: 'short' }) : '—'
const formatMoney = formatFCFA

const load = async () => {
  loading.value = true
  try { commandes.value = await getCommandesPharmacie() } catch { commandes.value = [] }
  loading.value = false
}

const confirmer = async (id) => {
  busyId.value = id
  try {
    const res = await confirmerCommandePharmacie(id)
    if (res.success) {
      notifySuccess('Commande confirmée — prête pour facturation')
      await load()
    } else notifyError(res.error || 'Erreur')
  } catch (e) {
    notifyError(e.error || 'Erreur')
  } finally {
    busyId.value = null
  }
}

const openAnnule = (c) => {
  annuleModal.value = c
  motifAnnulation.value = ''
}

const submitAnnule = async () => {
  if (!annuleModal.value || !motifAnnulation.value.trim()) return
  busyId.value = annuleModal.value.id
  try {
    const res = await annulerCommandePharmacie(annuleModal.value.id, motifAnnulation.value.trim())
    if (res.success) {
      notifySuccess('Commande annulée')
      annuleModal.value = null
      await load()
    } else notifyError(res.error || 'Erreur')
  } catch (e) {
    notifyError(e.error || 'Erreur')
  } finally {
    busyId.value = null
  }
}

onMounted(load)
</script>
