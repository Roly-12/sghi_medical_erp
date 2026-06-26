<template>
  <div class="p-6">
    <div class="flex justify-between items-center mb-6">
      <h1 class="text-2xl font-bold">Inventaire Pharmacie</h1>
      <button @click="openForm()" class="bg-indigo-600 text-white px-4 py-2 rounded-lg text-sm">
        + Nouveau produit
      </button>
    </div>

    <!-- Formulaire d'ajout/modification -->
    <div v-if="showForm" class="bg-white rounded-lg shadow p-6 mb-6 border-l-4 border-indigo-500">
      <h2 class="font-semibold mb-4">{{ editing ? 'Modifier' : 'Ajouter' }} un produit</h2>
      <form class="grid gap-3 md:grid-cols-2" @submit.prevent="submitProduct">
        <input v-model="form.code" placeholder="Code" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.nom" placeholder="Nom" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.categorie" placeholder="Catégorie" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.unite" placeholder="Unité (ex: boîte)" class="border rounded-lg px-3 py-2" required />
        <input v-model.number="form.quantite_stock" type="number" placeholder="Stock" class="border rounded-lg px-3 py-2" required />
        <input v-model.number="form.seuil_alerte" type="number" placeholder="Seuil alerte" class="border rounded-lg px-3 py-2" required />
        <input v-model.number="form.prix_achat" type="number" step="0.01" placeholder="Prix achat" class="border rounded-lg px-3 py-2" required />
        <input v-model.number="form.prix_vente" type="number" step="0.01" placeholder="Prix vente" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.lot" placeholder="Lot" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.date_fabrication" type="date" class="border rounded-lg px-3 py-2" required />
        <input v-model="form.date_peremption" type="date" class="border rounded-lg px-3 py-2" required />
        <div class="md:col-span-2 flex gap-2 justify-end">
          <button type="button" @click="closeForm" class="border px-4 py-2 rounded-lg">Annuler</button>
          <button type="submit" class="bg-green-600 text-white px-4 py-2 rounded-lg">
            {{ editing ? 'Modifier' : 'Ajouter' }}
          </button>
        </div>
      </form>
    </div>

    <!-- Stats -->
    <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
      <div class="bg-white rounded-lg shadow p-4">
        <p class="text-gray-500 text-sm">Total produits</p>
        <p class="text-2xl font-bold">{{ stats.total }}</p>
      </div>
      <div class="bg-white rounded-lg shadow p-4">
        <p class="text-gray-500 text-sm">Stock critique</p>
        <p class="text-2xl font-bold text-red-600">{{ stats.critiques }}</p>
      </div>
      <div class="bg-white rounded-lg shadow p-4">
        <p class="text-gray-500 text-sm">Produits périmés</p>
        <p class="text-2xl font-bold text-orange-600">{{ stats.perimes }}</p>
      </div>
      <div class="bg-white rounded-lg shadow p-4">
        <p class="text-gray-500 text-sm">Valeur stock</p>
        <p class="text-2xl font-bold text-green-600">{{ formatFCFA(stats.valeur) }}</p>
      </div>
    </div>

    <!-- Tableau -->
    <div class="bg-white rounded-lg shadow overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-gray-50">
            <tr>
              <th class="px-4 py-2 text-left">Code</th>
              <th class="px-4 py-2 text-left">Produit</th>
              <th class="px-4 py-2 text-center">Stock</th>
              <th class="px-4 py-2 text-left">Seuil</th>
              <th class="px-4 py-2 text-center">Prix vente</th>
              <th class="px-4 py-2 text-center">Péremption</th>
              <th class="px-4 py-2 text-center">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="produit in produits" :key="produit.id" class="border-t hover:bg-gray-50">
              <td class="px-4 py-2 font-mono text-xs">{{ produit.code }}</td>
              <td class="px-4 py-2 font-medium">{{ produit.nom }}</td>
              <td class="px-4 py-2 text-center" :class="produit.est_critique ? 'text-red-600 font-bold' : ''">
                {{ produit.quantite_stock }}
              </td>
              <td class="px-4 py-2">{{ produit.seuil_alerte }}</td>
              <td class="px-4 py-2 text-center">{{ formatFCFA(produit.prix_vente) }}</td>
              <td class="px-4 py-2 text-center" :class="isExpired(produit.date_peremption) ? 'text-red-600' : ''">
                {{ formatDate(produit.date_peremption) }}
              </td>
              <td class="px-4 py-2 text-center">
                <button @click="editProduct(produit)" class="text-blue-600 hover:text-blue-800 mr-2" title="Modifier">
                  <span class="material-symbols-outlined text-sm">edit</span>
                </button>
                <button @click="handleDeleteProduct(produit.id)" class="text-red-600 hover:text-red-800" title="Supprimer">
                  <span class="material-symbols-outlined text-sm">delete</span>
                </button>
              </td>
            </tr>
            <tr v-if="!produits.length">
              <td colspan="7" class="px-4 py-8 text-center text-gray-500">Aucun produit en inventaire</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { getPharmacyProducts, getCriticalProducts, createProduct, updateProduct, deleteProduct as deleteProductApi } from '../api'
import { notifySuccess, notifyError } from '../utils/notify'
import { formatFCFA } from '../utils/money'

const produits = ref([])
const stats = ref({ total: 0, critiques: 0, perimes: 0, valeur: 0 })
const showForm = ref(false)
const editing = ref(false)
const form = ref({
  id: null,
  code: '', nom: '', categorie: 'MEDICAMENT', unite: 'boîte',
  quantite_stock: 0, seuil_alerte: 5, prix_achat: 0, prix_vente: 0,
  lot: 'LOT001', date_fabrication: '', date_peremption: '',
})

const formatDate = (date) => date ? new Date(date).toLocaleDateString('fr-FR') : '—'
const isExpired = (date) => date && new Date(date) < new Date()

const openForm = (product = null) => {
  if (product) {
    editing.value = true
    form.value = { ...product }
  } else {
    editing.value = false
    form.value = {
      id: null, code: '', nom: '', categorie: 'MEDICAMENT', unite: 'boîte',
      quantite_stock: 0, seuil_alerte: 5, prix_achat: 0, prix_vente: 0,
      lot: 'LOT001', date_fabrication: '', date_peremption: '',
    }
  }
  showForm.value = true
}

const closeForm = () => {
  showForm.value = false
  editing.value = false
}

const load = async () => {
  try {
    const [all, critiques] = await Promise.all([
      getPharmacyProducts(),
      getCriticalProducts().catch(() => []),
    ])
    produits.value = all || []
    const perimes = all?.filter(p => isExpired(p.date_peremption)) || []
    const valeur = all?.reduce((sum, p) => sum + (p.quantite_stock || 0) * (p.prix_vente || 0), 0) || 0
    stats.value = {
      total: all?.length || 0,
      critiques: critiques?.length || 0,
      perimes: perimes.length,
      valeur: valeur,
    }
  } catch (e) {
    notifyError('Erreur chargement inventaire')
  }
}

const submitProduct = async () => {
  try {
    if (editing.value) {
      await updateProduct(form.value.id, form.value)
      notifySuccess('Produit modifié')
    } else {
      await createProduct(form.value)
      notifySuccess('Produit ajouté')
    }
    closeForm()
    await load()
  } catch (e) {
    notifyError(e.error || e.detail || 'Erreur sauvegarde produit')
  }
}

const editProduct = (product) => {
  openForm(product)
}

const handleDeleteProduct = async (id) => {
  if (!confirm('Supprimer ce produit définitivement ?')) return
  try {
    await deleteProductApi(id)
    notifySuccess('Produit supprimé')
    await load()
  } catch (e) {
    notifyError('Erreur suppression produit')
  }
}

onMounted(load)
</script>