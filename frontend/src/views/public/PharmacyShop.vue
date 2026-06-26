<template>
  <section class="space-y-6">
    <PageHero title="Pharmacie en ligne" subtitle="Parcourez le catalogue du CHU — commande après connexion.">
      <div class="mt-5 flex gap-2">
        <button
          @click="tab = 'shop'"
          :class="tab === 'shop' ? 'bg-white text-sghi-teal' : 'bg-white/20 text-white'"
          class="px-4 py-2 rounded-xl text-sm font-semibold transition"
        >Catalogue</button>
        <button
          @click="tab = 'orders'; loadCommandes()"
          :class="tab === 'orders' ? 'bg-white text-sghi-teal' : 'bg-white/20 text-white'"
          class="px-4 py-2 rounded-xl text-sm font-semibold transition"
        >Mes commandes</button>
      </div>
    </PageHero>

    <template v-if="tab === 'shop'">
      <div
        v-if="staffPreview"
        class="rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900 mb-4"
      >
        Commande patient désactivée en mode aperçu personnel.
      </div>
      <input
        v-model="search"
        placeholder="Rechercher un produit..."
        class="w-full max-w-md px-4 py-2.5 rounded-xl border border-slate-200"
      />

      <div class="grid md:grid-cols-2 xl:grid-cols-3 gap-5">
        <article
          v-for="p in filtered"
          :key="p.id"
          class="bg-white rounded-2xl border border-slate-100 shadow-sm hover:shadow-md transition flex flex-col overflow-hidden"
        >
          <div class="h-28 bg-gradient-to-br from-purple-50 to-indigo-50 flex items-center justify-center">
            <span class="material-symbols-outlined text-5xl text-purple-300">medication</span>
          </div>
          <div class="p-5 flex flex-col flex-1">
            <span class="text-xs font-semibold uppercase text-purple-600">{{ p.categorie || 'Produit' }}</span>
            <h3 class="font-bold text-lg mt-1">{{ p.nom }}</h3>
            <p class="text-indigo-600 font-bold text-xl mt-2">{{ formatFCFA(p.prix_vente) }}</p>
            <p class="text-xs mt-1" :class="p.quantite_stock > 5 ? 'text-green-600' : 'text-orange-600'">
              {{ p.quantite_stock > 0 ? `${p.quantite_stock} en stock` : 'Rupture de stock' }}
            </p>
            <button
              @click="addToCart(p)"
              :disabled="!p.quantite_stock || staffPreview"
              class="mt-auto pt-4 w-full py-2.5 rounded-xl font-semibold text-sm transition"
              :class="p.quantite_stock ? 'bg-indigo-600 text-white hover:bg-indigo-700' : 'bg-slate-100 text-slate-400 cursor-not-allowed'"
            >
              Ajouter au panier
            </button>
          </div>
        </article>
      </div>

      <Transition name="slide">
        <div v-if="cart.length" class="fixed bottom-6 left-4 right-4 md:left-auto md:right-6 md:w-96 bg-white rounded-2xl shadow-2xl border border-slate-100 z-50 overflow-hidden">
          <div class="bg-indigo-600 text-white px-5 py-3 flex justify-between items-center">
            <span class="font-semibold">Panier ({{ cartCount }})</span>
            <span class="font-bold">{{ formatFCFA(total) }}</span>
          </div>
          <div class="max-h-48 overflow-y-auto p-4 space-y-2">
            <div v-for="(item, i) in cart" :key="i" class="flex items-center justify-between text-sm">
              <span>{{ item.nom }} × {{ item.qty }}</span>
              <div class="flex items-center gap-2">
                <button @click="item.qty > 1 ? item.qty-- : cart.splice(i,1)" class="w-6 h-6 rounded bg-slate-100">−</button>
                <button @click="item.qty++" class="w-6 h-6 rounded bg-slate-100">+</button>
              </div>
            </div>
          </div>
          <button @click="order" class="w-full bg-green-600 text-white py-3 font-semibold hover:bg-green-700 transition">
            Passer commande
          </button>
        </div>
      </Transition>
    </template>

    <template v-else>
      <div v-if="loadingOrders" class="text-center py-12 text-slate-400">Chargement...</div>
      <div v-else-if="!mesCommandes.length" class="text-center py-12 text-slate-400">
        <span class="material-symbols-outlined text-5xl mb-2">shopping_bag</span>
        <p>Aucune commande pour le moment</p>
      </div>
      <div v-else class="space-y-4">
        <article v-for="c in mesCommandes" :key="c.id" class="bg-white rounded-2xl border p-5 shadow-sm">
          <div class="flex justify-between items-start gap-3 mb-3">
            <div>
              <p class="font-semibold">Commande #{{ c.id }}</p>
              <p class="text-sm text-slate-500">{{ formatDate(c.created_at) }}</p>
            </div>
            <span :class="badgeClass(c.statut)" class="text-xs px-2.5 py-1 rounded-full font-bold uppercase">
              {{ statutLabel(c.statut) }}
            </span>
          </div>
          <ul class="text-sm text-slate-600 space-y-1 mb-3">
            <li v-for="(l, i) in c.lignes" :key="i">
              {{ l.produit }} × {{ l.quantite }} — {{ formatFCFA(l.sous_total) }}
            </li>
          </ul>
          <p class="font-semibold text-indigo-700">Total : {{ formatFCFA(c.montant_total) }}</p>
          <p v-if="c.motif_annulation" class="mt-3 text-sm text-red-700 bg-red-50 rounded-lg px-3 py-2">
            {{ c.motif_annulation }}
          </p>
          <div v-if="c.facture_id" class="mt-3 flex flex-wrap gap-2">
            <p class="text-sm text-sky-700 w-full">Facture {{ c.numero_facture }} émise</p>
            <router-link to="/billing" class="text-sm text-indigo-600 font-semibold">Voir mes factures →</router-link>
            <button
              @click="printFacture(c.facture_id, c.numero_facture)"
              class="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-slate-100 text-sm font-semibold hover:bg-slate-200"
            >
              <span class="material-symbols-outlined text-base">print</span> Imprimer
            </button>
          </div>
          <p v-else-if="c.statut === 'CONFIRME'" class="mt-3 text-sm text-amber-700">
            Commande confirmée — facture en cours de préparation
          </p>
          <p v-else-if="c.statut === 'EN_ATTENTE'" class="mt-3 text-sm text-slate-500">
            En attente de validation par la pharmacie
          </p>
        </article>
      </div>
    </template>

    <AuthPromptModal :show="showAuthModal" action="passer commande" @close="showAuthModal = false" />
  </section>
</template>
<script setup>
import { ref, computed, onMounted } from 'vue'
import { getPublicPharmacyProducts, createPharmacyOrder, getMesCommandes, openFacturePdf } from '../../api'
import { notifySuccess, notifyError } from '../../utils/notify'
import { formatFCFA } from '../../utils/money'
import { isAuthenticated, isStaffPatientPreview } from '../../utils/auth'

const staffPreview = computed(() => isStaffPatientPreview())
import AuthPromptModal from '../../components/AuthPromptModal.vue'
import PageHero from '../../components/PageHero.vue'

const showAuthModal = ref(false)

const tab = ref('shop')
const produits = ref([])
const cart = ref([])
const search = ref('')
const mesCommandes = ref([])
const loadingOrders = ref(false)

const filtered = computed(() => {
  if (!search.value.trim()) return produits.value
  const q = search.value.toLowerCase()
  return produits.value.filter(p => `${p.nom} ${p.categorie}`.toLowerCase().includes(q))
})

const cartCount = computed(() => cart.value.reduce((s, c) => s + c.qty, 0))
const total = computed(() => cart.value.reduce((s, c) => {
  const p = produits.value.find(x => x.id === c.produit_id)
  return s + (p?.prix_vente || 0) * c.qty
}, 0))

const statutLabel = (s) => ({
  EN_ATTENTE: 'En attente', CONFIRME: 'Confirmée', FACTUREE: 'Facturée',
  LIVREE: 'Livrée', ANNULE: 'Annulée',
}[s] || s)

const badgeClass = (s) => ({
  EN_ATTENTE: 'bg-amber-100 text-amber-800',
  CONFIRME: 'bg-green-100 text-green-800',
  FACTUREE: 'bg-sky-100 text-sky-800',
  ANNULE: 'bg-red-100 text-red-800',
}[s] || 'bg-slate-100')

const formatDate = (d) => d ? new Date(d).toLocaleString('fr-FR', { dateStyle: 'medium', timeStyle: 'short' }) : '—'

onMounted(async () => { produits.value = await getPublicPharmacyProducts() })

const loadCommandes = async () => {
  if (!isAuthenticated()) {
    showAuthModal.value = true
    tab.value = 'shop'
    return
  }
  loadingOrders.value = true
  try { mesCommandes.value = await getMesCommandes() } catch { mesCommandes.value = [] }
  loadingOrders.value = false
}

const addToCart = (p) => {
  if (staffPreview.value) return
  const ex = cart.value.find(c => c.produit_id === p.id)
  if (ex) ex.qty++
  else cart.value.push({ produit_id: p.id, nom: p.nom, qty: 1 })
}

const order = async () => {
  if (staffPreview.value) return
  if (!isAuthenticated()) {
    showAuthModal.value = true
    return
  }
  try {
    await createPharmacyOrder({ lignes: cart.value.map(c => ({ produit_id: c.produit_id, quantite: c.qty })) })
    notifySuccess('Commande envoyée — vous serez notifié après validation')
    cart.value = []
    tab.value = 'orders'
    await loadCommandes()
  } catch (e) {
    notifyError(e.error || 'Connectez-vous en tant que patient')
  }
}

const printFacture = async (id, numero) => {
  try {
    await openFacturePdf(id, numero)
  } catch (e) {
    notifyError(e.error || 'Erreur impression PDF')
  }
}
</script>
<style scoped>
.slide-enter-active, .slide-leave-active { transition: transform 0.3s, opacity 0.3s; }
.slide-enter-from, .slide-leave-to { transform: translateY(100%); opacity: 0; }
</style>
