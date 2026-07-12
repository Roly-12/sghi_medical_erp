<template>
  <div class="space-y-8">
    <div>
      <h1 class="sghi-page-title">Pharmacie hospitalière</h1>
      <p class="sghi-page-subtitle">Gestion des stocks, dispensation et commandes patients du CHU.</p>
    </div>

    <!-- Stats Pharmacie -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="sghi-card p-4">
        <p class="text-xs text-sghi-muted">Produits en stock</p>
        <p class="text-2xl font-bold text-sghi-ink">{{ stats.produits }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-red-500">
        <p class="text-xs text-sghi-muted">Stock critique</p>
        <p class="text-2xl font-bold text-red-600">{{ stats.critiques }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-yellow-500">
        <p class="text-xs text-sghi-muted">Commandes en attente</p>
        <p class="text-2xl font-bold text-yellow-600">{{ stats.commandes }}</p>
      </div>
      <div class="sghi-card p-4 border-l-4 border-l-blue-500">
        <p class="text-xs text-sghi-muted">Mouvements aujourd'hui</p>
        <p class="text-2xl font-bold text-blue-600">{{ stats.mouvements }}</p>
      </div>
    </div>

    <!-- Graphiques Pharmacien -->
    <RoleStatsCharts role="PHARMACIEN" :stats="stats" />

    <!-- Cartes -->
    <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
      <router-link
        v-for="card in cards"
        :key="card.to"
        :to="card.to"
        class="sghi-card sghi-card-hover p-4 sm:p-6 group block"
      >
        <div class="w-11 h-11 rounded-xl bg-sghi-copper-soft text-sghi-copper flex items-center justify-center mb-4 group-hover:bg-sghi-copper group-hover:text-white transition">
          <span class="material-symbols-outlined">{{ card.icon }}</span>
        </div>
        <h3 class="font-display font-semibold text-sghi-ink">{{ card.title }}</h3>
        <p class="text-sm text-sghi-muted mt-1">{{ card.desc }}</p>
      </router-link>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getPharmacyProductsStats, getCommandesPharmacie, getPharmacyMovements, formatApiError } from '../api'
import { notifyError } from '../utils/notify'
import RoleStatsCharts from '../components/RoleStatsCharts.vue'

const stats = ref({ produits: 0, critiques: 0, commandes: 0, mouvements: 0 })

const cards = [
  { to: '/pharmacie/inventaire', icon: 'inventory_2', title: 'Inventaire', desc: 'Stock, alertes rupture et produits critiques.' },
  { to: '/pharmacie/commandes', icon: 'shopping_cart', title: 'Commandes patients', desc: 'Valider et préparer les commandes en ligne.' },
  { to: '/pharmacie/mouvement', icon: 'swap_horiz', title: 'Mouvements', desc: 'Entrées, sorties et ajustements de stock.' },
  { to: '/pharmacie/fournisseurs', icon: 'local_shipping', title: 'Fournisseurs', desc: 'Référentiel et contacts fournisseurs.' },
  { to: '/pharmacie/historique', icon: 'history', title: 'Historique', desc: 'Traçabilité des opérations pharmacie.' },
  { to: '/billing', icon: 'receipt_long', title: 'Facturation', desc: 'Factures liées aux dispensations.' },
]

onMounted(async () => {
  try {
    const [produitsStats, commandes, mouvements] = await Promise.all([
      getPharmacyProductsStats(),
      getCommandesPharmacie('EN_ATTENTE'),
      getPharmacyMovements(),
    ])
    stats.value.produits = produitsStats?.total || 0
    stats.value.critiques = produitsStats?.critiques || 0
    stats.value.commandes = commandes.length || 0
    stats.value.mouvements = mouvements.length || 0
  } catch (e) {
    notifyError(formatApiError(e, 'Impossible de charger les statistiques pharmacie.'))
  }
})
</script>