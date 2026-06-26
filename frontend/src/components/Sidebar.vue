<template>
  <div
    v-if="isOpen && variant === 'patient'"
    class="fixed inset-0 bg-sghi-ink/40 z-30 lg:hidden backdrop-blur-sm"
    @click="closeSidebar"
  />
  <div
    v-if="isOpen && variant === 'staff'"
    class="fixed inset-0 bg-sghi-ink/40 z-30 lg:hidden backdrop-blur-sm"
    @click="closeSidebar"
  />

  <aside
    :class="[
      'fixed left-0 z-40 flex flex-col bg-white dark:bg-slate-900 border-r border-sghi-border dark:border-gray-700 transition-transform duration-300 overflow-hidden',
      variant === 'patient' ? 'top-0 h-screen w-72' : 'top-16 h-[calc(100vh-4rem)] w-64 lg:w-72',
      isOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0',
    ]"
  >
    <div v-if="variant === 'patient'" class="shrink-0 p-5 border-b border-sghi-border dark:border-gray-700 bg-linear-to-br from-sghi-teal to-[#0a4a42] text-white">
      <router-link to="/accueil" class="flex items-center gap-4 group" @click="closeSidebar">
        <SiteLogo size="lg" />
        <div class="min-w-0 flex-1">
          <p class="font-display font-bold text-sm leading-tight truncate">{{ siteName }}</p>
          <p class="text-[10px] uppercase tracking-widest text-white/70 font-semibold">CHU · Brazzaville</p>
          <p class="text-[10px] text-white/55">République du Congo</p>
        </div>
      </router-link>
    </div>

    <nav class="flex-1 overflow-y-auto p-4 space-y-6">
      <div>
        <p class="px-3 mb-2 text-[10px] font-bold uppercase tracking-widest text-sghi-sage dark:text-gray-400">
          {{ sectionLabel }}
        </p>
        <div class="space-y-0.5">
          <router-link
            v-for="item in menuItems"
            :key="item.to"
            :to="item.to"
            class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium text-sghi-muted dark:text-gray-400 hover:bg-sghi-teal-soft dark:hover:bg-slate-800 hover:text-sghi-teal dark:hover:text-white transition"
            active-class="!bg-sghi-teal-soft dark:!bg-slate-800 !text-sghi-teal dark:!text-white font-semibold"
            @click="closeSidebar"
          >
            <span class="material-symbols-outlined text-[20px]">{{ item.icon }}</span>
            <span>{{ item.label }}</span>
          </router-link>
        </div>
      </div>

      <div v-if="secondaryItems.length">
        <p class="px-3 mb-2 text-[10px] font-bold uppercase tracking-widest text-sghi-sage dark:text-gray-400">
          {{ secondaryLabel }}
        </p>
        <div class="space-y-0.5">
          <router-link
            v-for="item in secondaryItems"
            :key="item.to"
            :to="item.to"
            class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium text-sghi-muted dark:text-gray-400 hover:bg-sghi-sand dark:hover:bg-slate-800 transition"
            active-class="!bg-sghi-sand dark:!bg-slate-800 !text-sghi-ink dark:!text-white font-semibold"
            @click="closeSidebar"
          >
            <span class="material-symbols-outlined text-[20px]">{{ item.icon }}</span>
            <span>{{ item.label }}</span>
          </router-link>
        </div>
      </div>
    </nav>

    <div class="shrink-0 px-4 py-3 border-t border-sghi-border dark:border-gray-700 space-y-0.5">
      <div class="flex items-center justify-between px-3 py-2">
        <span class="text-[10px] font-bold uppercase tracking-widest text-sghi-sage dark:text-gray-400">Affichage</span>
        <ThemeToggle />
      </div>
      <p class="px-3 mb-2 text-[10px] font-bold uppercase tracking-widest text-sghi-sage dark:text-gray-400">Informations</p>
      <router-link
        v-for="item in footerNavItems"
        :key="item.to"
        :to="item.to"
        class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium text-sghi-muted dark:text-gray-400 hover:bg-sghi-sand dark:hover:bg-slate-800 transition"
        active-class="!bg-sghi-sand dark:!bg-slate-800 !text-sghi-ink dark:!text-white font-semibold"
        @click="closeSidebar"
      >
        <span class="material-symbols-outlined text-[20px]">{{ item.icon }}</span>
        <span>{{ item.label }}</span>
      </router-link>
    </div>

    <div v-if="variant === 'patient'" class="shrink-0 p-4 border-t border-sghi-border dark:border-gray-700 bg-sghi-sand/40 dark:bg-slate-800/40 space-y-2">
      <template v-if="authenticated">
        <div class="px-3 py-2 rounded-xl bg-white dark:bg-slate-800 border border-sghi-border dark:border-gray-700">
          <p class="text-sm font-semibold text-sghi-ink dark:text-white truncate">{{ displayName }}</p>
          <p v-if="patientId" class="text-[10px] text-sghi-sage dark:text-gray-400 font-mono mt-0.5">{{ patientId }}</p>
        </div>
        <button
          type="button"
          class="w-full flex items-center justify-center gap-2 px-3 py-2.5 rounded-xl text-sm font-medium text-red-600 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-900/20 transition"
          @click="logout"
        >
          <span class="material-symbols-outlined text-[18px]">logout</span>
          Déconnexion
        </button>
      </template>
      <template v-else>
        <router-link to="/login" class="sghi-btn-primary w-full text-sm! py-2.5!" @click="closeSidebar">
          Connexion
        </router-link>
        <router-link to="/register" class="sghi-btn-ghost w-full text-sm! py-2.5! justify-center" @click="closeSidebar">
          Créer un compte
        </router-link>
      </template>
    </div>
  </aside>
</template>

<script setup>
import { ref, watch, computed, inject } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  getUserRole,
  isPatient as checkPatient,
  isStaff as checkStaff,
  isAuthenticated,
  isStaffPatientPreview,
  getRoleLabel,
  getDisplayName,
  getCurrentUser,
  STAFF_ROLES,
} from '../utils/auth'
import { logout as apiLogout } from '../api'
import { performLogout } from '../utils/auth'
import SiteLogo from './SiteLogo.vue'
import ThemeToggle from './ThemeToggle.vue'

const props = defineProps({
  modelValue: { type: Boolean, default: false },
  variant: { type: String, default: 'staff' },
})

const emit = defineEmits(['update:modelValue'])
const route = useRoute()
const router = useRouter()
const isOpen = ref(props.modelValue)
const siteSettings = inject('siteSettings', ref({ nom_site: 'SGHI Medical' }))
const siteName = computed(() => siteSettings.value?.nom_site || 'SGHI Medical')
const authenticated = computed(() => isAuthenticated())
const displayName = computed(() => getDisplayName())
const role = computed(() => getUserRole())

const patientId = computed(() => {
  const user = getCurrentUser()
  return user.identifiant || null
})

const PUBLIC_PATIENT_MAIN = [
  { to: '/accueil', icon: 'home', label: 'Accueil' },
  { to: '/medecins', icon: 'medical_services', label: 'Médecins' },
  { to: '/rendez-vous', icon: 'calendar_month', label: 'Rendez-vous' },
  { to: '/pharmacie-boutique', icon: 'medication', label: 'Pharmacie' },
]

const FOOTER_NAV = [
  { to: '/a-propos', icon: 'info', label: 'À propos' },
  { to: '/contact', icon: 'contact_mail', label: 'Contact' },
]

const PATIENT_CONNECTED_NAV = [
  { to: '/mon-espace', icon: 'dashboard', label: 'Mon espace' },
  { to: '/accueil', icon: 'home', label: 'Accueil' },
  { to: '/medecins', icon: 'medical_services', label: 'Médecins' },
  { to: '/rendez-vous', icon: 'calendar_month', label: 'Rendez-vous' },
  { to: '/pharmacie-boutique', icon: 'medication', label: 'Pharmacie' },
  { to: '/mon-plan-soins', icon: 'healing', label: 'Plan de soins' },
  { to: '/messages', icon: 'chat', label: 'Messages' },
  { to: '/mes-resultats', icon: 'science', label: 'Résultats labo' },
  { to: '/billing', icon: 'receipt_long', label: 'Mes factures' },
]

const LABORANTIN_NAV = [
  { to: '/laboratoire/laborantin', icon: 'dashboard', label: 'Tableau de bord' },
  { to: '/laboratoire/laborantin/samples', icon: 'inventory_2', label: 'Échantillons' },
  { to: '/laboratoire/laborantin/results', icon: 'science', label: 'Saisie résultats' },
  { to: '/laboratoire/laborantin/inventory', icon: 'biotech', label: 'Inventaire' },
  { to: '/notifications', icon: 'notifications', label: 'Notifications' },
  { to: '/profil', icon: 'account_circle', label: 'Mon profil' },
]

const BIOLOGISTE_NAV = [
  { to: '/laboratoire/biologiste', icon: 'dashboard', label: 'Tableau de bord' },
  { to: '/laboratoire/biologiste/validation', icon: 'verified', label: 'Validation' },
  { to: '/laboratoire/biologiste/resultats', icon: 'science', label: 'Résultats' },
  { to: '/laboratory', icon: 'biotech', label: 'Prescriptions labo' },
  { to: '/notifications', icon: 'notifications', label: 'Notifications' },
  { to: '/profil', icon: 'account_circle', label: 'Mon profil' },
]

const COMPTABLE_NAV = [
  { to: '/comptabilite-hub', icon: 'dashboard', label: 'Comptabilité' },
  { to: '/comptabilite/paiements', icon: 'payments', label: 'Paiements espèces' },
  { to: '/comptabilite/journal', icon: 'menu_book', label: 'Journal' },
  { to: '/billing', icon: 'receipt_long', label: 'Factures' },
  { to: '/notifications', icon: 'notifications', label: 'Notifications' },
  { to: '/profil', icon: 'account_circle', label: 'Mon profil' },
]

const STAFF_ITEMS = [
  { to: '/dashboard', icon: 'dashboard', label: 'Tableau de bord', roles: STAFF_ROLES, group: 'main' },
  { to: '/medecin', icon: 'medical_services', label: 'Espace médecin', roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'], group: 'main' },
  { to: '/secretariat', icon: 'desk', label: 'Secrétariat', roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE'], group: 'main' },
  { to: '/pharmacie-hub', icon: 'pharmacy', label: 'Pharmacie CHU', roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'], group: 'main' },
  { to: '/comptabilite-hub', icon: 'account_balance', label: 'Comptabilité', roles: ['ADMIN', 'SUPER_ADMIN', 'COMPTABLE'], group: 'main' },
  { to: '/infirmerie-hub', icon: 'monitor_heart', label: 'Infirmerie', roles: ['ADMIN', 'SUPER_ADMIN', 'INFIRMIER'], group: 'main' },
  { to: '/profil', icon: 'account_circle', label: 'Mon profil', roles: STAFF_ROLES, group: 'user' },
  { to: '/patients', icon: 'groups', label: 'Patients', roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER'], group: 'care' },
  { to: '/consultations', icon: 'stethoscope', label: 'Consultations', roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'SECRETAIRE'], group: 'care' },
  { to: '/agenda', icon: 'calendar_month', label: 'Agenda RDV', roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN'], group: 'care' },
  { to: '/infirmerie', icon: 'monitor_heart', label: 'Infirmerie', roles: ['ADMIN', 'SUPER_ADMIN', 'INFIRMIER', 'MEDECIN'], group: 'care' },
  { to: '/beds', icon: 'bed', label: 'Lits', roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'INFIRMIER'], group: 'care' },
  { to: '/hospitalisations', icon: 'local_hospital', label: 'Hospitalisations', roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'INFIRMIER'], group: 'care' },
  { to: '/prescriptions', icon: 'medication', label: 'Prescriptions', roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'], group: 'care' },
  { to: '/doctors', icon: 'badge', label: 'Médecins', roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE'], group: 'admin' },
  { to: '/pharmacie/inventaire', icon: 'inventory_2', label: 'Inventaire', roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'], group: 'pharma' },
  { to: '/pharmacie/commandes', icon: 'shopping_cart', label: 'Commandes patients', roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN', 'SECRETAIRE'], group: 'pharma' },
  { to: '/pharmacie/mouvement', icon: 'swap_horiz', label: 'Mouvements', roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'], group: 'pharma' },
  { to: '/pharmacie/fournisseurs', icon: 'local_shipping', label: 'Fournisseurs', roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'], group: 'pharma' },
  { to: '/pharmacie/historique', icon: 'history', label: 'Historique', roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'], group: 'pharma' },
  { to: '/billing', icon: 'receipt_long', label: 'Facturation', roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'PHARMACIEN'], group: 'finance' },
  { to: '/reports', icon: 'analytics', label: 'Rapports', roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'], group: 'finance' },
  { to: '/infrastructure', icon: 'domain', label: 'Infrastructure', roles: ['ADMIN', 'SUPER_ADMIN'], group: 'admin' },
  { to: '/notifications', icon: 'notifications', label: 'Notifications', roles: STAFF_ROLES, group: 'admin' },
  { to: '/rh', icon: 'groups', label: 'RH', roles: ['ADMIN', 'SUPER_ADMIN'], group: 'admin' },
  { to: '/audit', icon: 'history', label: 'Audit', roles: ['ADMIN', 'SUPER_ADMIN'], group: 'admin' },
  { to: '/admin/users', icon: 'manage_accounts', label: 'Utilisateurs', roles: ['ADMIN', 'SUPER_ADMIN'], group: 'admin' },
  { to: '/settings', icon: 'settings', label: 'Paramètres', roles: ['ADMIN', 'SUPER_ADMIN'], group: 'admin' },
  { to: '/laboratory', icon: 'science', label: 'Laboratoire', roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'BIOLOGISTE'], group: 'lab' },
]

const filteredStaff = computed(() => {
  const r = role.value
  if (!r) return STAFF_ITEMS.filter(i => i.to === '/dashboard')
  return STAFF_ITEMS.filter(item => item.roles.includes(r) || r === 'SUPER_ADMIN')
})

const footerNavItems = FOOTER_NAV

const menuItems = computed(() => {
  if (props.variant === 'patient') {
    if (isStaffPatientPreview()) return PUBLIC_PATIENT_MAIN
    return authenticated.value ? PATIENT_CONNECTED_NAV : PUBLIC_PATIENT_MAIN
  }
  if (checkPatient() && !checkStaff()) return PATIENT_CONNECTED_NAV
  const r = role.value
  if (r === 'LABORANTIN') return LABORANTIN_NAV
  if (r === 'BIOLOGISTE') return BIOLOGISTE_NAV
  if (r === 'COMPTABLE') return COMPTABLE_NAV
  if (!r && checkStaff()) return STAFF_ITEMS.filter(i => i.to === '/dashboard')
  if (!r) return []

  const items = filteredStaff.value
  const dashboardItem = items.find(i => i.to === '/dashboard')
  const otherItems = items.filter(i => i.to !== '/dashboard')
  return dashboardItem ? [dashboardItem, ...otherItems] : items
})

const secondaryItems = computed(() => {
  if (props.variant === 'patient') return []
  if (checkPatient() && !checkStaff()) return []
  const r = role.value
  if (['LABORANTIN', 'BIOLOGISTE', 'COMPTABLE'].includes(r)) return []
  if (!r || r === 'SECRETAIRE' || r === 'PHARMACIEN') {
    return filteredStaff.value.filter(i => !menuItems.value.find(m => m.to === i.to))
  }
  return filteredStaff.value.filter(i => ['admin', 'pharma', 'lab'].includes(i.group) && !menuItems.value.find(m => m.to === i.to))
})

const sectionLabel = computed(() => {
  if (props.variant === 'patient') return authenticated.value ? 'Mon parcours patient' : 'Services CHU'
  if (checkPatient() && !checkStaff()) return 'Mon parcours patient'
  if (role.value === 'LABORANTIN') return 'Laboratoire — Laborantin'
  if (role.value === 'BIOLOGISTE') return 'Laboratoire — Biologiste'
  if (role.value === 'COMPTABLE') return 'Comptabilité CHU'
  return getRoleLabel(role.value) || 'Navigation'
})

const secondaryLabel = computed(() => {
  if (props.variant === 'patient') return ''
  if (checkPatient() && !checkStaff()) return 'Parcours public'
  if (['PHARMACIEN', 'SECRETAIRE'].includes(role.value)) return 'Administration'
  return 'Autres modules'
})

const logout = async () => {
  await performLogout(router, apiLogout)
}

watch(() => props.modelValue, v => { isOpen.value = v })
watch(isOpen, v => emit('update:modelValue', v))
watch(() => route.path, () => { if (window.innerWidth < 1024) isOpen.value = false })
const closeSidebar = () => { if (window.innerWidth < 1024) isOpen.value = false }
</script>
