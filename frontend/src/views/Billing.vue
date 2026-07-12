<template>
  <div class="p-4 sm:p-6">
    <div class="sghi-page-header mb-6">
      <div>
        <h1 class="sghi-title-responsive text-gray-800">{{ isPatient ? 'Mes factures' : 'Facturation' }}</h1>
        <p class="text-gray-500 mt-1">{{ isPatient ? 'Consultez et payez vos factures' : 'Gestion des factures et paiements' }}</p>
      </div>
      <div v-if="canManageBilling" class="flex flex-wrap gap-2 mt-2 sm:mt-0">
        <button @click="openFacturerCommandeModal" class="bg-indigo-600 text-white px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-indigo-700">
          <span class="material-symbols-outlined text-sm">medication</span>
          Facturer une commande pharmacie
        </button>
        <button @click="openCreateFactureModal" class="bg-white border border-slate-200 text-slate-700 px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-slate-50">
          <span class="material-symbols-outlined text-sm">receipt</span>
          Facture manuelle
        </button>
        <button @click="showJournal = !showJournal" class="bg-slate-600 text-white px-4 py-2 rounded-lg">
          Journal comptable
        </button>
        <button @click="handleExportPaiements" class="bg-green-600 text-white px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-green-700">
          <span class="material-symbols-outlined text-sm">download</span>
          Export paiements CSV
        </button>
      </div>
    </div>

    <div v-if="showJournal && canManageBilling" class="bg-white rounded-xl shadow-sm p-4 mb-6 overflow-x-auto">
      <h3 class="font-semibold mb-3">Journal comptable (immuable)</h3>
      <table class="w-full text-sm">
        <thead><tr class="text-left text-gray-500"><th class="py-2">Date</th><th>Opération</th><th>Montant</th><th>Réf.</th></tr></thead>
        <tbody>
          <tr v-for="j in journal" :key="j.id" class="border-t">
            <td class="py-2">{{ formatDate(j.date_operation) }}</td>
            <td>{{ j.type_operation }}</td>
            <td>{{ formatMoney(j.montant) }}</td>
            <td>{{ j.reference }}</td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- Stats (personnel uniquement) -->
    <div v-if="canManageBilling" class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
      <div class="bg-white rounded-xl shadow-sm p-4">
        <p class="text-sm text-gray-500">Total factures</p>
        <p class="text-2xl font-bold">{{ stats.total_factures }}</p>
      </div>
      <div class="bg-white rounded-xl shadow-sm p-4">
        <p class="text-sm text-gray-500">En attente</p>
        <p class="text-2xl font-bold text-yellow-600">{{ stats.en_attente }}</p>
      </div>
      <div class="bg-white rounded-xl shadow-sm p-4">
        <p class="text-sm text-gray-500">Payées</p>
        <p class="text-2xl font-bold text-green-600">{{ stats.payees }}</p>
      </div>
      <div class="bg-white rounded-xl shadow-sm p-4">
        <p class="text-sm text-gray-500">Chiffre d'affaires</p>
        <p class="text-2xl font-bold text-indigo-600">{{ formatMoney(stats.ca) }}</p>
      </div>
    </div>

    <!-- Assurances / tiers-payant (personnel) -->
    <div v-if="canManageBilling" class="bg-white rounded-xl shadow-sm p-4 mb-6 border border-violet-100">
      <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-4">
        <div>
          <h2 class="text-lg font-semibold text-violet-900">Assurances & tiers-payant</h2>
          <p class="text-sm text-violet-700">Gérer les organismes et affiliations patients</p>
        </div>
        <button @click="showAssuranceModal = true" class="px-4 py-2 bg-violet-600 text-white rounded-xl text-sm font-semibold hover:bg-violet-700">
          Nouvelle assurance
        </button>
      </div>
      <div class="grid md:grid-cols-2 gap-4 mb-4">
        <div v-for="a in assurances" :key="a.id" class="border rounded-xl p-4">
          <p class="font-semibold">{{ a.nom }}</p>
          <p class="text-sm text-slate-500">Code {{ a.code }} · Réduction {{ a.taux_reduction }}%</p>
        </div>
        <p v-if="!assurances.length" class="text-slate-400 text-sm col-span-2">Aucune assurance enregistrée</p>
      </div>
      <form @submit.prevent="submitPatientAssurance" class="grid sm:grid-cols-2 lg:grid-cols-4 gap-3 items-end border-t pt-4">
        <select v-model="affiliation.patient_id" class="border rounded-lg px-3 py-2 text-sm" required>
          <option value="">Patient</option>
          <option v-for="p in patients" :key="p.id" :value="p.id">{{ p.nom }} {{ p.prenom }}</option>
        </select>
        <select v-model="affiliation.assurance_id" class="border rounded-lg px-3 py-2 text-sm" required>
          <option value="">Assurance</option>
          <option v-for="a in assurances" :key="a.id" :value="a.id">{{ a.nom }}</option>
        </select>
        <input v-model="affiliation.numero_affiliation" placeholder="N° affiliation" class="border rounded-lg px-3 py-2 text-sm" required />
        <button type="submit" class="px-4 py-2 bg-indigo-600 text-white rounded-lg text-sm font-semibold">Affilier patient</button>
      </form>
    </div>

    <!-- Commandes pharmacie à facturer (personnel) -->
    <div v-if="canManageBilling" class="bg-white rounded-xl shadow-sm overflow-hidden mb-6 border border-sky-100">
      <div class="p-4 border-b bg-sky-50 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div>
          <h2 class="text-lg font-semibold text-sky-900">Commandes pharmacie à facturer</h2>
          <p class="text-sm text-sky-700">Sélectionnez une commande confirmée pour générer la facture patient</p>
        </div>
        <button
          @click="openFacturerCommandeModal"
          class="shrink-0 inline-flex items-center gap-2 px-4 py-2 bg-sky-600 text-white rounded-xl text-sm font-semibold hover:bg-sky-700"
        >
          <span class="material-symbols-outlined text-base">add</span>
          Sélectionner une commande
        </button>
      </div>
      <div v-if="commandesAFacturer.length" class="divide-y">
        <div
          v-for="c in commandesAFacturer"
          :key="c.id"
          class="p-4 flex flex-col md:flex-row md:items-center justify-between gap-4 hover:bg-sky-50/50 cursor-pointer transition"
          @click="selectCommandeForFacture(c)"
        >
          <div>
            <p class="font-semibold">Commande #{{ c.id }} — {{ c.patient }}</p>
            <p class="text-sm text-gray-500">{{ formatDate(c.created_at) }}</p>
            <ul class="text-sm text-gray-600 mt-1">
              <li v-for="(l, i) in c.lignes" :key="i">{{ l.produit }} × {{ l.quantite }}</li>
            </ul>
            <p class="font-medium text-indigo-700 mt-1">{{ formatMoney(c.montant_total) }}</p>
          </div>
          <button
            @click.stop="facturerCommande(c.id)"
            :disabled="factureBusy === c.id"
            class="shrink-0 inline-flex items-center gap-2 px-4 py-2 bg-indigo-600 text-white rounded-xl font-semibold text-sm hover:bg-indigo-700 disabled:opacity-50"
          >
            <span class="material-symbols-outlined text-base">receipt</span>
            Émettre la facture
          </button>
        </div>
      </div>
      <p v-else class="p-6 text-center text-slate-400 text-sm">
        Aucune commande confirmée en attente — validez d'abord les commandes dans
        <router-link to="/pharmacie/commandes" class="text-indigo-600 font-medium">Commandes patients</router-link>
      </p>
    </div>

    <!-- Liste des factures -->
    <div class="bg-white rounded-xl shadow-sm overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full">
          <thead class="bg-gray-50">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">N° Facture</th>
              <th v-if="canManageBilling" class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Patient</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Montant</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Reste à payer</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Statut</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Date échéance</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Actions</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-gray-200">
            <tr v-for="facture in factures" :key="facture.id" class="hover:bg-gray-50">
              <td class="px-6 py-4 text-sm font-medium text-gray-900">
                <span>{{ facture.numero_facture }}</span>
                <span v-if="facture.commande_pharmacie_id" class="block mt-1 text-xs text-purple-600">
                  Commande pharmacie #{{ facture.commande_pharmacie_id }}
                </span>
              </td>
              <td v-if="canManageBilling" class="px-6 py-4">
                <p class="font-medium">{{ facture.patient }}</p>
                <p class="text-xs text-gray-500">ID: #{{ facture.patient_id }}</p>
              </td>
              <td class="px-6 py-4 text-sm">{{ formatMoney(facture.montant_apres_reduction) }}</td>
              <td class="px-6 py-4 text-sm font-medium" :class="facture.montant_restant > 0 ? 'text-red-600' : 'text-green-600'">
                {{ formatMoney(facture.montant_restant) }}
              </td>
              <td class="px-6 py-4">
                <span :class="getStatutClass(facture.statut)" class="px-2 py-1 rounded-full text-xs font-medium">
                  {{ getStatutText(facture.statut) }}
                </span>
              </td>
              <td class="px-6 py-4 text-sm text-gray-500">{{ formatDate(facture.date_echeance) }}</td>
              <td class="px-6 py-4">
                <div class="flex gap-2">
                  <button @click="viewFacture(facture)" class="text-indigo-600 hover:text-indigo-900">
                    <span class="material-symbols-outlined text-sm">visibility</span>
                  </button>
                  <button @click="openPaymentModal(facture)" v-if="(canRecordCash || canPayMobile) && facture.montant_restant > 0" class="text-green-600 hover:text-green-900">
                    <span class="material-symbols-outlined text-sm">payments</span>
                  </button>
                  <button
                    @click="downloadInvoice(facture)"
                    :disabled="!facture.telechargement_autorise"
                    :class="facture.telechargement_autorise ? 'text-red-600 hover:text-red-900' : 'text-slate-300 cursor-not-allowed'"
                    :title="facture.telechargement_autorise ? (isPatient ? 'Imprimer' : 'PDF') : 'Paiement requis avant téléchargement'"
                  >
                    <span class="material-symbols-outlined text-sm">{{ isPatient ? 'print' : 'picture_as_pdf' }}</span>
                  </button>
                </div>
              </td>
            </tr>
            <tr v-if="factures.length === 0">
              <td colspan="7" class="px-6 py-8 text-center text-gray-500">Aucune facture trouvée</td>
            </tr>
          </tbody>
        </table>
      </div>
      <div v-if="facturesTotalPages > 1" class="sghi-pagination">
        <span class="">{{ facturesTotal }} facture(s) — page {{ facturesPage }} / {{ facturesTotalPages }}</span>
        <div class="flex gap-2">
          <button type="button" :disabled="facturesPage <= 1" @click="goToFacturesPage(facturesPage - 1)" class="sghi-pagination-btn">← Préc.</button>
          <button type="button" :disabled="facturesPage >= facturesTotalPages" @click="goToFacturesPage(facturesPage + 1)" class="sghi-pagination-btn">Suiv. →</button>
        </div>
      </div>
    </div>

    <!-- Modal Paiement -->
    <div v-if="showPaymentModal" class="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
      <div class="bg-white rounded-xl shadow-xl w-full max-w-md p-6">
        <h2 class="text-xl font-bold mb-4">Effectuer un paiement</h2>
        <p class="text-sm text-gray-600 mb-4">Facture: {{ selectedFacture?.numero_facture }}</p>
        <p class="text-sm text-gray-600 mb-4">Reste à payer: {{ formatMoney(selectedFacture?.montant_restant) }}</p>
        
        <form @submit.prevent="submitPayment">
          <div class="mb-4">
            <label class="block text-sm font-medium mb-1">Montant à payer</label>
            <input type="number" v-model="payment.montant" step="0.01" :max="selectedFacture?.montant_restant" class="w-full border rounded-lg px-3 py-2" required>
          </div>
          <div class="mb-4">
            <label class="block text-sm font-medium mb-1">Mode de paiement</label>
            <select v-model="payment.mode_paiement" class="w-full border rounded-lg px-3 py-2" required>
              <option value="">Sélectionner</option>
              <template v-if="canPayMobile">
                <option value="MTN">MTN Mobile Money</option>
                <option value="AIRTEL">Airtel Money</option>
                <option value="ORANGE">Orange Money</option>
                <option value="CARTE">Carte bancaire</option>
              </template>
              <template v-else-if="canRecordCash && !canManageBilling">
                <option value="ESPECES">Espèces (guichet)</option>
              </template>
              <template v-else>
                <option value="ESPECES">Espèces</option>
                <option value="MTN">MTN Mobile Money</option>
                <option value="AIRTEL">Airtel Money</option>
              </template>
            </select>
            <p v-if="canPayMobile" class="text-xs text-slate-500 mt-1">
              Configurez votre compte mobile money et votre code à 4 chiffres dans <router-link to="/profil" class="text-sghi-teal underline">Mon profil</router-link>.
            </p>
            <p v-else-if="canRecordCash && !canManageBilling" class="text-xs text-slate-500 mt-1">Enregistrement du paiement espèces effectué au guichet.</p>
          </div>
          <div v-if="canPayMobile && ['MTN','AIRTEL','ORANGE'].includes(payment.mode_paiement)" class="mb-4 space-y-3">
            <div>
              <label class="block text-sm font-medium mb-1">Numéro mobile money</label>
              <input type="tel" v-model="payment.telephone" class="w-full border rounded-lg px-3 py-2" placeholder="06X XXX XXXX" required>
            </div>
            <div>
              <label class="block text-sm font-medium mb-1">Code de confirmation (4 chiffres)</label>
              <PasswordInput
                v-model="payment.code_confirmation"
                maxlength="4"
                inputmode="numeric"
                input-class="w-full border rounded-lg px-3 py-2 text-center tracking-widest"
                placeholder="••••"
                required
              />
            </div>
          </div>
          <div class="mb-4" v-if="canPayMobile && payment.mode_paiement === 'CARTE'">
            <label class="block text-sm font-medium mb-1">Numéro de carte</label>
            <input type="text" v-model="payment.reference" class="w-full border rounded-lg px-3 py-2" placeholder="0000 0000 0000 0000" required>
          </div>
          <div class="flex justify-end gap-3">
            <button type="button" @click="closePaymentModal" class="px-4 py-2 border rounded-lg hover:bg-gray-50">Annuler</button>
            <button type="submit" class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700">Confirmer paiement</button>
          </div>
        </form>
      </div>
    </div>

    <!-- Modal détail facture -->
    <div v-if="showDetailModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4" @click.self="closeDetailModal">
      <div v-if="detailLoading" class="bg-white rounded-2xl p-12 text-slate-400">Chargement...</div>
      <div v-else-if="factureDetail" class="bg-white rounded-2xl shadow-xl w-full max-w-2xl max-h-[90vh] overflow-y-auto">
        <div class="p-6 border-b flex justify-between items-start gap-4">
          <div>
            <h2 class="text-xl font-bold">{{ factureDetail.numero_facture }}</h2>
            <p class="text-sm text-slate-500">{{ factureDetail.patient }}</p>
            <span :class="getStatutClass(factureDetail.statut)" class="inline-block mt-2 px-2 py-1 rounded-full text-xs font-medium">
              {{ getStatutText(factureDetail.statut) }}
            </span>
            <p v-if="factureDetail.commande_pharmacie_id" class="text-xs text-purple-600 mt-1">
              Commande pharmacie #{{ factureDetail.commande_pharmacie_id }}
            </p>
          </div>
          <button @click="closeDetailModal" class="text-slate-400 hover:text-slate-600">
            <span class="material-symbols-outlined">close</span>
          </button>
        </div>
        <div class="p-4 sm:p-6 space-y-4">
          <div class="grid grid-cols-2 gap-4 text-sm">
            <div><span class="text-slate-500">Émission</span><p class="font-medium">{{ formatDate(factureDetail.date_creation) }}</p></div>
            <div><span class="text-slate-500">Échéance</span><p class="font-medium">{{ formatDate(factureDetail.date_echeance) }}</p></div>
          </div>
          <table class="w-full text-sm">
            <thead class="bg-slate-50 text-slate-500 text-xs uppercase">
              <tr><th class="text-left p-2">Description</th><th class="p-2 text-center">Qté</th><th class="p-2 text-right">P.U.</th><th class="p-2 text-right">Total</th></tr>
            </thead>
            <tbody>
              <tr v-for="(l, i) in factureDetail.lignes" :key="i" class="border-t">
                <td class="p-2">{{ l.description }}</td>
                <td class="p-2 text-center">{{ l.quantite }}</td>
                <td class="p-2 text-right">{{ formatMoney(l.prix_unitaire) }}</td>
                <td class="p-2 text-right font-medium">{{ formatMoney(l.total) }}</td>
              </tr>
            </tbody>
          </table>
          <div class="text-right space-y-1 text-sm border-t pt-4">
            <p>Total : <strong>{{ formatMoney(factureDetail.montant_total) }}</strong></p>
            <p v-if="factureDetail.reduction_appliquee">Réduction : −{{ formatMoney(factureDetail.reduction_appliquee) }}</p>
            <p class="text-lg">À payer : <strong class="text-indigo-700">{{ formatMoney(factureDetail.montant_apres_reduction) }}</strong></p>
            <p v-if="factureDetail.montant_restant > 0" class="text-red-600">Reste : {{ formatMoney(factureDetail.montant_restant) }}</p>
          </div>
          <div v-if="factureDetail.paiements?.length" class="text-sm">
            <p class="font-semibold mb-2">Paiements</p>
            <ul class="space-y-1 text-slate-600">
              <li v-for="(p, i) in factureDetail.paiements" :key="i">
                {{ formatMoney(p.montant) }} — {{ p.mode_paiement }} ({{ formatDate(p.date_paiement) }})
              </li>
            </ul>
          </div>
        </div>
        <div class="p-4 border-t flex justify-end gap-2">
          <button
            @click="downloadInvoice(factureDetail)"
            :disabled="!factureDetail.telechargement_autorise"
            class="inline-flex items-center gap-1 px-4 py-2 rounded-xl text-sm font-semibold"
            :class="factureDetail.telechargement_autorise ? 'bg-slate-100 hover:bg-slate-200' : 'bg-slate-100 text-slate-400 cursor-not-allowed'"
            :title="factureDetail.telechargement_autorise ? 'Imprimer PDF' : 'Paiement requis avant téléchargement'"
          >
            <span class="material-symbols-outlined text-base">print</span> Imprimer PDF
          </button>
          <button @click="closeDetailModal" class="px-4 py-2 border rounded-xl text-sm">Fermer</button>
        </div>
      </div>
    </div>

    <!-- Modal facturer commande pharmacie -->
    <div v-if="showFacturerCommandeModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4" @click.self="showFacturerCommandeModal = false">
      <div class="bg-white rounded-2xl shadow-xl w-full max-w-lg p-6 max-h-[90vh] overflow-y-auto">
        <h2 class="text-xl font-bold mb-1">Facturer une commande pharmacie</h2>
        <p class="text-sm text-slate-500 mb-5">La facture apparaîtra dans « Mes factures » du patient</p>

        <label class="block text-sm font-medium mb-2">Commande à facturer *</label>
        <select
          v-model="selectedCommandeId"
          class="w-full border rounded-xl px-4 py-3 mb-4 text-sm"
          required
        >
          <option value="">— Choisir une commande confirmée —</option>
          <option v-for="c in commandesAFacturer" :key="c.id" :value="c.id">
            #{{ c.id }} — {{ c.patient }} — {{ formatMoney(c.montant_total) }} ({{ c.lignes.length }} article{{ c.lignes.length > 1 ? 's' : '' }})
          </option>
        </select>

        <div v-if="selectedCommande" class="bg-slate-50 rounded-xl p-4 mb-5 border border-slate-100">
          <p class="font-semibold text-slate-900">{{ selectedCommande.patient }}</p>
          <p class="text-xs text-slate-500 mb-3">{{ formatDate(selectedCommande.created_at) }}</p>
          <table class="w-full text-sm">
            <thead>
              <tr class="text-left text-slate-500 text-xs">
                <th class="pb-2">Produit</th>
                <th class="pb-2 text-center">Qté</th>
                <th class="pb-2 text-right">Total</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="(l, i) in selectedCommande.lignes" :key="i" class="border-t border-slate-200">
                <td class="py-2">{{ l.produit }}</td>
                <td class="py-2 text-center">{{ l.quantite }}</td>
                <td class="py-2 text-right font-medium">{{ formatMoney(l.sous_total) }}</td>
              </tr>
            </tbody>
            <tfoot>
              <tr class="border-t-2 border-slate-300">
                <td colspan="2" class="pt-3 font-semibold">Total facture</td>
                <td class="pt-3 text-right font-bold text-indigo-700">{{ formatMoney(selectedCommande.montant_total) }}</td>
              </tr>
            </tfoot>
          </table>
        </div>

        <p v-else-if="!commandesAFacturer.length" class="text-sm text-amber-700 bg-amber-50 rounded-xl px-4 py-3 mb-4">
          Aucune commande confirmée disponible. Confirmez d'abord les commandes dans la pharmacie.
        </p>

        <div class="flex flex-wrap gap-2 justify-end">
          <button type="button" @click="showFacturerCommandeModal = false" class="px-4 py-2 border rounded-xl">Annuler</button>
          <button
            type="button"
            @click="submitFacturerCommande"
            :disabled="!selectedCommandeId || factureBusy"
            class="px-4 py-2 bg-indigo-600 text-white rounded-xl font-semibold disabled:opacity-50"
          >
            Émettre la facture
          </button>
        </div>
      </div>
    </div>

    <!-- Modal assurance -->
    <div v-if="showAssuranceModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div class="bg-white rounded-xl shadow-xl w-full max-w-md p-6">
        <h2 class="text-xl font-bold mb-4">Nouvelle assurance</h2>
        <form @submit.prevent="submitAssurance" class="space-y-3">
          <input v-model="newAssurance.nom" placeholder="Nom" class="w-full border rounded-lg px-3 py-2" required />
          <input v-model="newAssurance.code" placeholder="Code" class="w-full border rounded-lg px-3 py-2" required />
          <input v-model.number="newAssurance.taux_reduction" type="number" min="0" max="100" placeholder="Taux réduction %" class="w-full border rounded-lg px-3 py-2" required />
          <input v-model="newAssurance.contact" placeholder="Contact" class="w-full border rounded-lg px-3 py-2" />
          <input v-model="newAssurance.telephone" placeholder="Téléphone" class="w-full border rounded-lg px-3 py-2" />
          <input v-model="newAssurance.email" type="email" placeholder="Email" class="w-full border rounded-lg px-3 py-2" />
          <div class="flex flex-wrap gap-2 justify-end">
            <button type="button" @click="showAssuranceModal = false" class="px-4 py-2 border rounded-lg">Annuler</button>
            <button type="submit" class="px-4 py-2 bg-violet-600 text-white rounded-lg">Enregistrer</button>
          </div>
        </form>
      </div>
    </div>

    <!-- Modal création facture -->
    <div v-if="showCreateModal" class="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div class="bg-white rounded-xl shadow-xl w-full max-w-lg p-6">
        <h2 class="text-xl font-bold mb-4">Nouvelle facture</h2>
        <form @submit.prevent="submitCreateFacture" class="space-y-3">
          <select v-model="newFacture.patient_id" class="w-full border rounded-lg px-3 py-2" required>
            <option value="">Patient</option>
            <option v-for="p in patients" :key="p.id" :value="p.id">{{ p.nom }} {{ p.prenom }}</option>
          </select>
          <input v-model="newFacture.date_echeance" type="date" class="w-full border rounded-lg px-3 py-2" required />
          <input v-model="newFacture.ligne.description" placeholder="Description ligne" class="w-full border rounded-lg px-3 py-2" />
          <select v-model="newFacture.ligne.type_ligne" class="w-full border rounded-lg px-3 py-2">
            <option value="CONSULTATION">Consultation (prérequis pour examens)</option>
            <option value="EXAMEN_LABO">Examen laboratoire</option>
            <option value="MEDICAMENT">Médicament</option>
            <option value="ACTE">Acte médical</option>
          </select>
          <p v-if="newFacture.ligne.type_ligne === 'EXAMEN_LABO'" class="text-xs text-amber-700 bg-amber-50 rounded-lg px-3 py-2">
            Les examens ne peuvent être facturés qu'après règlement d'une consultation pour ce patient.
          </p>
          <input v-model.number="newFacture.ligne.prix_unitaire" type="number" placeholder="Montant" class="w-full border rounded-lg px-3 py-2" />
          <div class="flex flex-wrap gap-2 justify-end">
            <button type="button" @click="showCreateModal = false" class="px-4 py-2 border rounded-lg">Annuler</button>
            <button type="submit" class="px-4 py-2 bg-indigo-600 text-white rounded-lg">Créer</button>
          </div>
        </form>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, computed, watch } from 'vue'
import { getFactures, getFacturesStats, getFacture, addPaiement, createFacture, addLigneFacture, getPatients, getJournalComptable, getCommandesPharmacieAFacturer, facturerCommandePharmacie, openFacturePdf, getAssurances, createAssurance, createPatientAssurance, exportPaiements, formatApiError } from '../api'
import { isPatient as checkPatient, isStaff as checkStaff, getUserRole } from '../utils/auth'
import { notifySuccess, notifyError } from '../utils/notify'
import { formatFCFA } from '../utils/money'
import PasswordInput from '../components/PasswordInput.vue'

const BILLING_STAFF_ROLES = ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'PHARMACIEN']
const CASH_ROLES = ['ADMIN', 'SUPER_ADMIN', 'COMPTABLE']

const isPatient = computed(() => checkPatient() && !checkStaff())
const canManageBilling = computed(() => BILLING_STAFF_ROLES.includes(getUserRole()))
const canRecordCash = computed(() => CASH_ROLES.includes(getUserRole()))
const canPayMobile = computed(() => isPatient.value)

const factures = ref([])
const facturesPage = ref(1)
const facturesTotalPages = ref(1)
const facturesTotal = ref(0)
const commandesAFacturer = ref([])
const factureBusy = ref(null)
const stats = ref({ total_factures: 0, en_attente: 0, payees: 0, ca: 0 })
const showPaymentModal = ref(false)
const showCreateModal = ref(false)
const showFacturerCommandeModal = ref(false)
const selectedCommandeId = ref('')
const showJournal = ref(false)
const journal = ref([])
const showDetailModal = ref(false)
const factureDetail = ref(null)
const detailLoading = ref(false)
const selectedFacture = ref(null)
const payment = ref({
  facture_id: null,
  montant: 0,
  mode_paiement: '',
  reference: '',
  code_confirmation: '',
  telephone: '',
})
const patients = ref([])
const newFacture = ref({ patient_id: '', date_echeance: '', notes: '', ligne: { type_ligne: 'CONSULTATION', description: '', quantite: 1, prix_unitaire: 0 } })
const assurances = ref([])
const showAssuranceModal = ref(false)
const newAssurance = ref({ nom: '', code: '', taux_reduction: 10, contact: '', telephone: '', email: '' })
const affiliation = ref({ patient_id: '', assurance_id: '', numero_affiliation: '', date_debut: new Date().toISOString().slice(0, 10) })

const selectedCommande = computed(() =>
  commandesAFacturer.value.find(c => String(c.id) === String(selectedCommandeId.value)) || null
)

const formatMoney = formatFCFA

const formatDate = (date) => new Date(date).toLocaleDateString('fr-FR')

const getStatutClass = (statut) => {
  const classes = {
    'BROUILLON': 'bg-gray-100 text-gray-800',
    'EN_ATTENTE': 'bg-yellow-100 text-yellow-800',
    'PARTIELLEMENT_PAYEE': 'bg-orange-100 text-orange-800',
    'PAYEE': 'bg-green-100 text-green-800',
    'ANNULEE': 'bg-red-100 text-red-800'
  }
  return classes[statut] || 'bg-gray-100 text-gray-800'
}

const getStatutText = (statut) => {
  const texts = {
    'BROUILLON': 'Brouillon',
    'EN_ATTENTE': 'En attente',
    'PARTIELLEMENT_PAYEE': 'Partiellement payée',
    'PAYEE': 'Payée',
    'ANNULEE': 'Annulée'
  }
  return texts[statut] || statut
}

const loadAssurances = async () => {
  if (!canManageBilling.value) return
  try { assurances.value = await getAssurances() } catch (e) {
    assurances.value = []
    notifyError(formatApiError(e, 'Impossible de charger les assurances.'))
  }
}

const submitAssurance = async () => {
  try {
    await createAssurance(newAssurance.value)
    notifySuccess('Assurance créée')
    showAssuranceModal.value = false
    newAssurance.value = { nom: '', code: '', taux_reduction: 10, contact: '', telephone: '', email: '' }
    await loadAssurances()
  } catch (e) {
    notifyError(e.error || 'Erreur')
  }
}

const submitPatientAssurance = async () => {
  try {
    await createPatientAssurance({
      ...affiliation.value,
      patient_id: Number(affiliation.value.patient_id),
      assurance_id: Number(affiliation.value.assurance_id),
    })
    notifySuccess('Patient affilié à l\'assurance')
    affiliation.value = { patient_id: '', assurance_id: '', numero_affiliation: '', date_debut: new Date().toISOString().slice(0, 10) }
  } catch (e) {
    notifyError(e.error || 'Erreur affiliation')
  }
}

const loadCommandesAFacturer = async () => {
  if (!canManageBilling.value) return
  try {
    commandesAFacturer.value = await getCommandesPharmacieAFacturer()
  } catch (e) {
    commandesAFacturer.value = []
    notifyError(formatApiError(e, 'Impossible de charger les commandes à facturer.'))
  }
}

const facturerCommande = async (id) => {
  factureBusy.value = id
  try {
    const res = await facturerCommandePharmacie(id)
    if (res.success) {
      notifySuccess(res.message || 'Facture émise — visible dans Mes factures du patient')
      showFacturerCommandeModal.value = false
      selectedCommandeId.value = ''
      await loadCommandesAFacturer()
      await loadFactures()
    } else notifyError(res.error || 'Erreur')
  } catch (e) {
    notifyError(e.error || 'Erreur facturation')
  } finally {
    factureBusy.value = null
  }
}

const openFacturerCommandeModal = async () => {
  await loadCommandesAFacturer()
  selectedCommandeId.value = ''
  showFacturerCommandeModal.value = true
}

const selectCommandeForFacture = (c) => {
  selectedCommandeId.value = c.id
  showFacturerCommandeModal.value = true
}

const submitFacturerCommande = () => {
  if (!selectedCommandeId.value) return
  facturerCommande(Number(selectedCommandeId.value))
}

const loadFactures = async () => {
  try {
    const data = await getFactures(facturesPage.value, 25)
    factures.value = data.items || []
    facturesTotalPages.value = data.pages || 1
    facturesTotal.value = data.total || 0

    if (canManageBilling.value) {
      try {
        const s = await getFacturesStats()
        stats.value = s
      } catch {
        // Les stats sont secondaires à l'affichage de la liste ; un échec ici
        // ne doit pas empêcher de voir les factures elles-mêmes.
      }
    }
  } catch (error) {
    notifyError(formatApiError(error, 'Impossible de charger les factures.'))
  }
}

const goToFacturesPage = (p) => {
  if (p < 1 || p > facturesTotalPages.value) return
  facturesPage.value = p
  loadFactures()
}

const loadJournal = async () => {
  try { journal.value = await getJournalComptable() } catch (e) {
    journal.value = []
    notifyError(formatApiError(e, 'Impossible de charger le journal comptable.'))
  }
}

watch(showJournal, (v) => { if (v) loadJournal() })

const viewFacture = async (facture) => {
  detailLoading.value = true
  showDetailModal.value = true
  factureDetail.value = null
  try {
    factureDetail.value = await getFacture(facture.id)
  } catch (e) {
    notifyError(e.error || 'Impossible de charger la facture')
    showDetailModal.value = false
  } finally {
    detailLoading.value = false
  }
}

const closeDetailModal = () => {
  showDetailModal.value = false
  factureDetail.value = null
}

const openPaymentModal = (facture) => {
  selectedFacture.value = facture
  const defaultMode = canPayMobile.value ? 'MTN' : 'ESPECES'
  payment.value = {
    facture_id: facture.id,
    montant: facture.montant_restant,
    mode_paiement: defaultMode,
    reference: '',
    code_confirmation: '',
    telephone: '',
  }
  showPaymentModal.value = true
}

const closePaymentModal = () => {
  showPaymentModal.value = false
  selectedFacture.value = null
}

const submitPayment = async () => {
  try {
    const payload = {
      montant: payment.value.montant,
      mode_paiement: payment.value.mode_paiement,
      reference: payment.value.reference,
      code_confirmation: payment.value.code_confirmation || undefined,
      payment_details: payment.value.mode_paiement === 'CARTE'
        ? { card_number: payment.value.reference }
        : undefined,
    }
    if (['MTN', 'AIRTEL', 'ORANGE'].includes(payment.value.mode_paiement)) {
      payload.reference = `${payment.value.mode_paiement}-${payment.value.telephone}-${Date.now().toString().slice(-6)}`
    }
    await addPaiement(payment.value.facture_id, payload)
    notifySuccess('Paiement enregistré')
    closePaymentModal()
    loadFactures()
  } catch (error) {
    notifyError(error.error || 'Erreur paiement')
  }
}

const openCreateFactureModal = async () => {
  patients.value = await getPatients()
  showCreateModal.value = true
}

const submitCreateFacture = async () => {
  const res = await createFacture({
    patient_id: Number(newFacture.value.patient_id),
    date_echeance: newFacture.value.date_echeance,
    notes: newFacture.value.notes,
  })
  if (res.id && newFacture.value.ligne.description) {
    await addLigneFacture({
      facture_id: res.id,
      ...newFacture.value.ligne,
      prix_unitaire: Number(newFacture.value.ligne.prix_unitaire),
    })
  }
  showCreateModal.value = false
  notifySuccess('Facture créée')
  loadFactures()
}

const downloadInvoice = async (facture) => {
  if (!facture?.telechargement_autorise) {
    notifyError('Paiement requis avant téléchargement du reçu')
    return
  }
  try {
    await openFacturePdf(facture.id, facture.numero_facture)
  } catch (e) {
    notifyError(e.error || 'Erreur lors de l\'impression PDF')
  }
}

const handleExportPaiements = () => {
  try {
    exportPaiements()
    notifySuccess('Export des paiements en cours...')
  } catch (e) {
    notifyError(e.error || 'Erreur lors de l\'export')
  }
}

onMounted(async () => {
  await loadFactures()
  await loadCommandesAFacturer()
  if (canManageBilling.value) {
    patients.value = await getPatients()
    await loadAssurances()
  }
})
</script>
