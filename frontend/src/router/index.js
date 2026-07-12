import { createRouter, createWebHistory } from 'vue-router'
import Login from '../views/Login.vue'
import StaffLogin from '../views/StaffLogin.vue'
import ForgotPassword from '../views/ForgotPassword.vue'
import ResetPassword from '../views/ResetPassword.vue'
import AdminUsers from '../views/AdminUsers.vue'
import Register from '../views/Register.vue'
import VerifyMFA from '../views/VerifyMFA.vue'
import Dashboard from '../views/Dashboard.vue'
import HomeLanding from '../views/HomeLanding.vue'
import PatientPortal from '../views/PatientPortal.vue'
import DoctorsPublic from '../views/public/DoctorsPublic.vue'
import BookAppointment from '../views/public/BookAppointment.vue'
import PharmacyShop from '../views/public/PharmacyShop.vue'
import Patients from '../views/Patients.vue'
import Beds from '../views/Beds.vue'
import Hospitalisations from '../views/Hospitalisations.vue'
import Doctors from '../views/Doctors.vue'
import Settings from '../views/Settings.vue'
import PharmacyInventory from '../views/PharmacyInventory.vue'
import PharmacyMovement from '../views/PharmacyMovement.vue'
import PharmacySuppliers from '../views/PharmacySuppliers.vue'
import PharmacyHistory from '../views/PharmacyHistory.vue'
import PharmacyOrdersStaff from '../views/PharmacyOrdersStaff.vue'
import Laboratory from '../views/Laboratory.vue'
import LaboratoryResults from '../views/LaboratoryResults.vue'
import Billing from '../views/Billing.vue'
import Infrastructure from '../views/Infrastructure.vue'
import Prescriptions from '../views/Prescriptions.vue'
import Consultations from '../views/Consultations.vue'
import Infirmerie from '../views/Infirmerie.vue'
import PatientMessages from '../views/PatientMessages.vue'
import PatientLabResults from '../views/public/PatientLabResults.vue'
import PatientCarePlan from '../views/PatientCarePlan.vue'
import AppointmentsStaff from '../views/AppointmentsStaff.vue'
import AuditLogs from '../views/AuditLogs.vue'
import Reports from '../views/Reports.vue'
import Notifications from '../views/Notifications.vue'
import RhPlanning from '../views/RhPlanning.vue'
import SecretariatHub from '../views/SecretariatHub.vue'
import PharmacieHub from '../views/PharmacieHub.vue'
import MedecinHub from '../views/MedecinHub.vue'
import MedecinAgenda from '../views/MedecinAgenda.vue'
import MedecinMessagerie from '../views/MedecinMessagerie.vue'
import BiologisteHub from '../views/BiologisteHub.vue'
import LaboratoireHub from '../views/LaboratoireHub.vue'
import BiologisteValidation from '../views/BiologisteValidation.vue'
import LaborantinHub from '../views/LaborantinHub.vue'
import ComptableHub from '../views/ComptableHub.vue'
import ComptablePaiements from '../views/ComptablePaiements.vue'
import ComptableJournal from '../views/ComptableJournal.vue'
import LaborantinDashboard from '../views/LaborantinDashboard.vue'
import LaborantinSamples from '../views/LaborantinSamples.vue'
import LaborantinInventory from '../views/LaborantinInventory.vue'
import LaborantinResultsEntry from '../views/LaborantinResultsEntry.vue'
import Profile from '../views/Profile.vue'
import InfirmierHub from '../views/InfirmierHub.vue'
import About from '../views/About.vue'
import Contact from '../views/Contact.vue'
import FirstSetup from '../views/FirstSetup.vue'
import {
  STAFF_ROLES,
  GUEST_PUBLIC_PATHS,
  getHomeRoute,
  getUserRole,
  canAccessRoute,
  isStaff,
  isPatient,
  isAuthenticated,
} from '../utils/auth'
import { fetchNeedsSetup } from '../utils/setupGate'

const STAFF = STAFF_ROLES

const routes = [
  {
    path: '/',
    redirect: () => getHomeRoute(),
  },
  { path: '/installation', name: 'FirstSetup', component: FirstSetup, meta: { requiresAuth: false, setupOnly: true } },
  { path: '/accueil', name: 'HomeLanding', component: HomeLanding, meta: { requiresAuth: false } },
  { path: '/a-propos', name: 'About', component: About, meta: { requiresAuth: false } },
  { path: '/contact', name: 'Contact', component: Contact, meta: { requiresAuth: false } },
  { path: '/login', name: 'Login', component: Login, meta: { requiresAuth: false } },
  { path: '/login-staff', name: 'StaffLogin', component: StaffLogin, meta: { requiresAuth: false } },
  { path: '/forgot-password', name: 'ForgotPassword', component: ForgotPassword, meta: { requiresAuth: false } },
  { path: '/reset-password', name: 'ResetPassword', component: ResetPassword, meta: { requiresAuth: false } },
  { path: '/register', name: 'Register', component: Register, meta: { requiresAuth: false } },
  { path: '/verify-mfa', name: 'VerifyMFA', component: VerifyMFA, meta: { requiresAuth: false } },

  // Parcours patient — sidebar verticale (visiteur ou connecté)
  { path: '/medecins', name: 'DoctorsPublic', component: DoctorsPublic, meta: { requiresAuth: false, guestBrowse: true } },
  { path: '/rendez-vous', name: 'BookAppointment', component: BookAppointment, meta: { requiresAuth: false, guestBrowse: true } },
  { path: '/pharmacie-boutique', name: 'PharmacyShop', component: PharmacyShop, meta: { requiresAuth: false, guestBrowse: true } },

  // Espace patient personnel (connexion requise)
  { path: '/mon-espace', name: 'PatientPortal', component: PatientPortal, meta: { requiresAuth: true, roles: ['PATIENT'] } },
  { path: '/messages', name: 'PatientMessages', component: PatientMessages, meta: { requiresAuth: true, roles: ['PATIENT'] } },
  { path: '/medecin/messagerie', name: 'MedecinMessagerie', component: MedecinMessagerie, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'] } },
  { path: '/mes-resultats', name: 'PatientLabResults', component: PatientLabResults, meta: { requiresAuth: true, roles: ['PATIENT'] } },
  { path: '/mon-plan-soins', name: 'PatientCarePlan', component: PatientCarePlan, meta: { requiresAuth: true, roles: ['PATIENT'] } },
  { path: '/billing', name: 'Billing', component: Billing, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'PHARMACIEN', 'COMPTABLE', 'PATIENT'] } },

  // Hubs métier CHU
  { path: '/secretariat', name: 'SecretariatHub', component: SecretariatHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE'] } },
  { path: '/pharmacie-hub', name: 'PharmacieHub', component: PharmacieHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'] } },
  { path: '/medecin', name: 'MedecinHub', component: MedecinHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'] } },
  { path: '/medecin/agenda', name: 'MedecinAgenda', component: MedecinAgenda, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'] } },
  { path: '/laboratoire-hub', redirect: '/laboratoire/biologiste' },
  { path: '/laboratoire/laborantin-hub', name: 'LaboratoireHub', component: LaboratoireHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'LABORANTIN'] } },
  { path: '/laboratoire/biologiste', name: 'BiologisteHub', component: BiologisteHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'BIOLOGISTE'] } },
  { path: '/laboratoire/biologiste/validation', name: 'BiologisteValidation', component: BiologisteValidation, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'BIOLOGISTE'] } },
  { path: '/laboratoire/biologiste/resultats', name: 'BiologisteResultats', component: LaboratoryResults, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'BIOLOGISTE'] } },
  { path: '/laboratoire/laborantin/hub', name: 'LaborantinHub', component: LaborantinHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'LABORANTIN'] } },
  { path: '/comptabilite-hub', name: 'ComptableHub', component: ComptableHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'COMPTABLE'] } },
  { path: '/comptabilite/paiements', name: 'ComptablePaiements', component: ComptablePaiements, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'COMPTABLE'] } },
  { path: '/comptabilite/journal', name: 'ComptableJournal', component: ComptableJournal, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'COMPTABLE'] } },
  { path: '/infirmerie-hub', name: 'InfirmierHub', component: InfirmierHub, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'INFIRMIER'] } },

  // Espace personnel soignant / administration
  { path: '/dashboard', name: 'Dashboard', component: Dashboard, meta: { requiresAuth: true, roles: STAFF } },
  { path: '/patients', name: 'Patients', component: Patients, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN', 'INFIRMIER'] } },
  { path: '/beds', name: 'Beds', component: Beds, meta: { requiresAuth: true, roles: STAFF } },
  { path: '/hospitalisations', name: 'Hospitalisations', component: Hospitalisations, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'INFIRMIER'] } },
  { path: '/doctors', name: 'Doctors', component: Doctors, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE'] } },
  { path: '/infrastructure', name: 'Infrastructure', component: Infrastructure, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN'] } },
  { path: '/prescriptions', name: 'Prescriptions', component: Prescriptions, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'] } },
  { path: '/consultations', name: 'Consultations', component: Consultations, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'SECRETAIRE'] } },
  { path: '/agenda', name: 'AppointmentsStaff', component: AppointmentsStaff, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'SECRETAIRE', 'MEDECIN'] } },
  { path: '/infirmerie', name: 'Infirmerie', component: Infirmerie, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'INFIRMIER', 'MEDECIN'] } },
  { path: '/audit', name: 'AuditLogs', component: AuditLogs, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN'] } },
  { path: '/rh', name: 'RhPlanning', component: RhPlanning, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN'] } },
  { path: '/settings', name: 'Settings', component: Settings, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN'] } },
  { path: '/admin/users', name: 'AdminUsers', component: AdminUsers, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN'] } },
  { path: '/profil', name: 'Profile', component: Profile, meta: { requiresAuth: true, roles: [...STAFF, 'PATIENT'] } },
  { path: '/pharmacie/inventaire', name: 'PharmacyInventory', component: PharmacyInventory, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'] } },
  { path: '/pharmacie/commandes', name: 'PharmacyOrdersStaff', component: PharmacyOrdersStaff, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN', 'SECRETAIRE'] } },
  { path: '/pharmacie/mouvement', name: 'PharmacyMovement', component: PharmacyMovement, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'] } },
  { path: '/pharmacie/fournisseurs', name: 'PharmacySuppliers', component: PharmacySuppliers, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'] } },
  { path: '/pharmacie/historique', name: 'PharmacyHistory', component: PharmacyHistory, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'PHARMACIEN'] } },
  { path: '/laboratory', name: 'Laboratory', component: Laboratory, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'BIOLOGISTE', 'LABORANTIN'] } },
  { path: '/laboratory/results', name: 'LaboratoryResults', component: LaboratoryResults, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN', 'BIOLOGISTE'] } },
  { path: '/laboratoire/laborantin', name: 'LaborantinDashboard', component: LaborantinDashboard, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'LABORANTIN'] } },
  { path: '/laboratoire/laborantin/samples', name: 'LaborantinSamples', component: LaborantinSamples, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'LABORANTIN'] } },
  { path: '/laboratoire/laborantin/inventory', name: 'LaborantinInventory', component: LaborantinInventory, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'LABORANTIN'] } },
  { path: '/laboratoire/laborantin/results', name: 'LaborantinResultsEntry', component: LaborantinResultsEntry, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'LABORANTIN'] } },

  { path: '/reports', name: 'Reports', component: Reports, meta: { requiresAuth: true, roles: ['ADMIN', 'SUPER_ADMIN', 'MEDECIN'] } },
  { path: '/notifications', name: 'Notifications', component: Notifications, meta: { requiresAuth: true, roles: STAFF } },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

router.beforeEach(async (to, from, next) => {
  const needsSetup = await fetchNeedsSetup()

  if (needsSetup) {
    if (to.path !== '/installation') {
      next('/installation')
      return
    }
    next()
    return
  }

  if (to.path === '/installation') {
    next('/login-staff')
    return
  }

  const authed = isAuthenticated()

  if (!authed && !GUEST_PUBLIC_PATHS.includes(to.path)) {
    next('/accueil')
    return
  }

  if ((to.path === '/login' || to.path === '/login-staff' || to.path === '/register') && authed) {
    next(getHomeRoute())
    return
  }

  // Les patients connectés peuvent consulter la page d'accueil publique (menu « Accueil »).

  if (authed && to.path === '/dashboard' && !isStaff()) {
    next('/mon-espace')
    return
  }

  if (authed && isPatient() && to.meta.roles && !to.meta.roles.includes('PATIENT')) {
    next('/mon-espace')
    return
  }

  if (authed && isStaff() && to.path === '/messages') {
    next(getUserRole() === 'MEDECIN' ? '/medecin/messagerie' : getHomeRoute())
    return
  }

  if (to.meta.roles && authed && isStaff()) {
    if (!canAccessRoute(to.meta)) {
      next(getHomeRoute())
      return
    }
  }

  next()
})

export { STAFF_ROLES }
export default router