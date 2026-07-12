<template>
  <div class="space-y-10">
    <PageHero
      title="À propos de nous"
      subtitle="Le Centre Hospitalier Universitaire SGHI — excellence clinique à Brazzaville."
    />

    <section class="sghi-card p-4 sm:p-4 sm:p-6 md:p-10">
      <h2 class="font-display text-2xl font-bold text-sghi-ink mb-4">Bienvenue chez nous</h2>
      <div class="prose-sghi space-y-4 text-sghi-muted leading-relaxed">
        <p>
          <strong class="text-sghi-ink">{{ siteName }}</strong> est un établissement de santé de référence
          en <strong class="text-sghi-ink">République du Congo</strong>, dédié à une prise en charge globale
          des patients : consultations, urgences, laboratoire, imagerie, pharmacie et hospitalisation.
        </p>
        <p>
          Situé à <strong class="text-sghi-ink">Brazzaville</strong>, notre CHU est accessible et organisé
          pour faciliter les parcours patients, les évacuations sanitaires et la coordination avec les
          partenaires médicaux du pays.
        </p>
        <p>
          Conformément au cahier des charges du système hospitalier intégré, nous déployons une
          <strong class="text-sghi-ink">plateforme numérique unifiée</strong> : dossier patient, rendez-vous en ligne,
          résultats de laboratoire, facturation, gestion des stocks et traçabilité des actes pour le personnel soignant.
        </p>
      </div>
    </section>

    <section class="grid md:grid-cols-2 gap-6">
      <div class="sghi-card p-4 sm:p-4 sm:p-6">
        <h3 class="font-display font-semibold text-lg text-sghi-ink mb-3">Notre mission</h3>
        <p class="text-sm text-sghi-muted leading-relaxed">
          Soigner, prévenir et accompagner chaque patient avec des protocoles rigoureux, une équipe qualifiée
          et des outils de diagnostic et d'intervention adaptés aux besoins du Congo.
        </p>
      </div>
      <div class="sghi-card p-4 sm:p-4 sm:p-6">
        <h3 class="font-display font-semibold text-lg text-sghi-ink mb-3">Notre engagement</h3>
        <ul class="text-sm text-sghi-muted space-y-2">
          <li class="flex gap-2"><span class="material-symbols-outlined text-sghi-teal text-lg">check_circle</span> Services de qualité à des tarifs transparents</li>
          <li class="flex gap-2"><span class="material-symbols-outlined text-sghi-teal text-lg">check_circle</span> Partenariats avec assurances et tiers-payant</li>
          <li class="flex gap-2"><span class="material-symbols-outlined text-sghi-teal text-lg">check_circle</span> Urgences et spécialistes 24h/24</li>
        </ul>
      </div>
    </section>

    <section>
      <h2 class="font-display text-xl font-bold text-sghi-ink mb-4">Piliers techniques (CdC ERP)</h2>
      <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <div v-for="p in pillars" :key="p.title" class="sghi-card p-5">
          <span class="material-symbols-outlined text-sghi-teal text-2xl">{{ p.icon }}</span>
          <h3 class="font-display font-semibold mt-3 text-sghi-ink">{{ p.title }}</h3>
          <p class="text-sm text-sghi-muted mt-2">{{ p.desc }}</p>
        </div>
      </div>
    </section>

    <section class="sghi-card p-4 sm:p-4 sm:p-6 bg-sghi-teal-soft/50 border-sghi-teal/20">
      <h3 class="font-display font-semibold text-sghi-ink mb-2">Valeurs au quotidien</h3>
      <p class="text-sm text-sghi-muted">
        Confidentialité, disponibilité, continuité des soins, hygiène et amélioration continue de la qualité —
        au service des patients, des familles et des visiteurs.
      </p>
    </section>
  </div>
</template>

<script setup>
import { ref, inject, computed, onMounted } from 'vue'
import PageHero from '../components/PageHero.vue'
import { getSettings } from '../api'

const siteSettings = inject('siteSettings', ref({ nom_site: 'SGHI Medical' }))
const siteName = computed(() => siteSettings.value?.nom_site || 'SGHI Medical')

const pillars = [
  { icon: 'groups', title: 'Dossier patient', desc: 'Identité, historique, hospitalisations et messagerie sécurisée.' },
  { icon: 'calendar_month', title: 'Agenda & RDV', desc: 'Prise de rendez-vous en ligne et gestion secrétariat.' },
  { icon: 'science', title: 'Laboratoire LIS', desc: 'Examens, validation biologiste, publication des résultats.' },
  { icon: 'medication', title: 'Pharmacie', desc: 'Stock, commandes patients, mouvements et alertes.' },
  { icon: 'receipt_long', title: 'Facturation', desc: 'Factures, paiements, assurances et journal comptable.' },
  { icon: 'shield', title: 'Sécurité & audit', desc: 'JWT, rôles, MFA et journalisation des actions sensibles.' },
]

onMounted(async () => {
  try {
    const s = await getSettings()
    siteSettings.value = { ...siteSettings.value, ...s }
  } catch (_) {}
})
</script>

<style scoped>
.prose-sghi p { margin: 0; }
</style>
