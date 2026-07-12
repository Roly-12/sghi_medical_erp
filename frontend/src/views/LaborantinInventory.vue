<template>
  <div class="p-4 sm:p-6">
    <div class="mb-6">
      <h1 class="sghi-title-responsive dark:text-white">Inventaire - Laborantin</h1>
      <p class="text-sm text-gray-500 dark:text-gray-400">Réactifs, consommables et gestion des stocks.</p>
    </div>

    <!-- Stats -->
    <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-4 border-l-4 border-l-blue-500">
        <p class="text-sm text-gray-500 dark:text-gray-400">Total articles</p>
        <p class="sghi-title-responsive dark:text-white">{{ stats.totalItems }}</p>
      </div>
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-4 border-l-4 border-l-red-500">
        <p class="text-sm text-gray-500 dark:text-gray-400">Stock critique</p>
        <p class="text-2xl font-bold text-red-600 dark:text-red-400">{{ stats.criticalStock }}</p>
      </div>
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-4 border-l-4 border-l-yellow-500">
        <p class="text-sm text-gray-500 dark:text-gray-400">Péremption proche</p>
        <p class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">{{ stats.nearExpiry }}</p>
      </div>
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-4 border-l-4 border-l-green-500">
        <p class="text-sm text-gray-500 dark:text-gray-400">Commandes actives</p>
        <p class="sghi-title-responsive dark:text-white">{{ stats.activeOrders }}</p>
      </div>
    </div>

    <!-- Filtres -->
    <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-4 mb-6">
      <div class="flex gap-3 flex-wrap">
        <button
          v-for="cat in categories"
          :key="cat"
          class="rounded-lg border dark:border-gray-700 px-3 py-1 text-sm hover:bg-gray-100 dark:hover:bg-slate-700 transition"
          :class="selectedCategory === cat ? 'bg-indigo-600 text-white border-indigo-600' : 'dark:text-gray-300'"
          @click="selectedCategory = cat"
        >
          {{ cat }}
        </button>
      </div>
    </div>

    <!-- Tableau -->
    <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-gray-50 dark:bg-slate-900 text-gray-600 dark:text-gray-400">
            <tr>
              <th class="px-4 py-3 text-left font-semibold">Article</th>
              <th class="px-4 py-3 text-left font-semibold">Lot</th>
              <th class="px-4 py-3 text-left font-semibold">Péremption</th>
              <th class="px-4 py-3 text-left font-semibold">Niveau</th>
              <th class="px-4 py-3 text-left font-semibold">Statut</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="filteredItems.length === 0" class="border-t dark:border-gray-700">
              <td colspan="5" class="px-4 py-8 text-center text-gray-500 dark:text-gray-400">Aucun article trouvé</td>
            </tr>
            <tr v-for="i in filteredItems" :key="i.id" class="border-t dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-slate-700 transition">
              <td class="px-4 py-3 dark:text-gray-300">
                <div class="flex items-center gap-2">
                  <span class="material-symbols-outlined text-gray-400">{{ i.icon || 'inventory_2' }}</span>
                  {{ i.nom }}
                </div>
              </td>
              <td class="px-4 py-3 dark:text-gray-300 font-mono text-xs">{{ i.lot }}</td>
              <td class="px-4 py-3" :class="i.isExpired ? 'text-red-600 dark:text-red-400 font-bold' : 'dark:text-gray-300'">
                {{ i.date_peremption || '—' }}
                <span v-if="i.isExpired" class="ml-1 text-xs bg-red-100 dark:bg-red-900/30 px-1 rounded">Périmé</span>
              </td>
              <td class="px-4 py-3">
                <div class="flex items-center gap-3">
                  <div class="w-32 h-2 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
                    <div class="h-full transition-all duration-500" :style="{ width: i.progress + '%', backgroundColor: i.progress < 30 ? '#ef4444' : i.progress < 60 ? '#f59e0b' : '#0d9488' }" />
                  </div>
                  <div class="text-xs dark:text-gray-400">{{ i.quantite_stock }}/{{ i.max }}</div>
                </div>
              </td>
              <td class="px-4 py-3">
                <span class="inline-block px-2 py-0.5 rounded-full text-xs" :class="i.status === 'Critique' ? 'bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-400' : i.status === 'OK' ? 'bg-green-100 text-green-700 dark:bg-green-900/30 dark:text-green-400' : 'bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300'">
                  {{ i.status }}
                </span>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Auto-Reorder -->
    <div class="mt-6 grid grid-cols-1 lg:grid-cols-2 gap-6">
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white flex items-center gap-2">
          <span class="material-symbols-outlined text-indigo-500">autorenew</span>
          Réapprovisionnement automatique
        </h2>
        <p class="text-sm text-gray-500 dark:text-gray-400 mt-2">Les articles en dessous du seuil seront automatiquement commandés.</p>
        <div class="mt-4 p-3 bg-gray-50 dark:bg-slate-700 rounded-lg">
          <p class="text-sm dark:text-gray-300">🔔 {{ stats.criticalStock }} article(s) à commander</p>
        </div>
        <button class="mt-4 rounded-lg bg-indigo-600 text-white px-4 py-2 text-sm hover:bg-indigo-700 transition" type="button">
          Gérer les seuils
        </button>
      </div>
      <div class="bg-white dark:bg-slate-800 rounded-xl shadow-sm p-5">
        <h2 class="font-semibold dark:text-white flex items-center gap-2">
          <span class="material-symbols-outlined text-blue-500">thermostat</span>
          Conditions de stockage
        </h2>
        <div class="mt-4 space-y-3">
          <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-slate-700 rounded-lg">
            <span class="dark:text-gray-300">🌡️ Température</span>
            <span class="font-semibold dark:text-white">4.2°C</span>
          </div>
          <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-slate-700 rounded-lg">
            <span class="dark:text-gray-300">💧 Humidité</span>
            <span class="font-semibold dark:text-white">45%</span>
          </div>
          <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-slate-700 rounded-lg">
            <span class="dark:text-gray-300">✅ Statut</span>
            <span class="font-semibold text-green-600 dark:text-green-400">Optimal</span>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue'
import { getPharmacyProducts, getPharmacyProductsStats } from '../api'

const items = ref([])
const stats = ref({ totalItems: 0, criticalStock: 0, nearExpiry: 0, activeOrders: 0 })
const selectedCategory = ref('Tous')

const categories = ['Tous', 'Réactifs', 'Consommables', 'Tubes', 'Général']

const filteredItems = computed(() => {
  if (selectedCategory.value === 'Tous') return items.value
  return items.value.filter(i => i.categorie === selectedCategory.value)
})

const isExpired = (date) => date && new Date(date) < new Date()

onMounted(async () => {
  try {
    // page_size=100 (maximum autorisé) car cette vue filtre par catégorie
    // côté client ; les stats globales (incluant les pages suivantes éventuelles)
    // viennent de l'endpoint /produits/stats, calculées côté serveur.
    const [productsPage, statsData] = await Promise.all([
      getPharmacyProducts(1, 100).catch(() => null),
      getPharmacyProductsStats().catch(() => null),
    ])
    const all = productsPage?.items || []

    const mappedItems = all.map(p => ({
      id: p.id,
      nom: p.nom,
      categorie: p.categorie || 'Général',
      lot: p.lot || '—',
      date_peremption: p.date_peremption || '',
      quantite_stock: p.quantite_stock || 0,
      max: Math.max(1, p.seuil_alerte * 2),
      progress: Math.min(100, Math.round((p.quantite_stock / Math.max(1, p.seuil_alerte * 2)) * 100)),
      status: p.est_critique ? 'Critique' : 'OK',
      isExpired: isExpired(p.date_peremption),
      icon: p.categorie === 'Réactifs' ? 'science' : 'inventory_2'
    }))

    items.value = mappedItems
    stats.value = {
      totalItems: statsData?.total ?? productsPage?.total ?? all.length,
      criticalStock: statsData?.critiques ?? 0,
      nearExpiry: mappedItems.filter(i => i.isExpired).length,
      activeOrders: 0,
    }
  } catch {
    items.value = []
  }
})
</script>