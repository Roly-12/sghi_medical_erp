<template>
  <div class="space-y-0">
    <!-- Bandeau accueil — à l'écoute des patients -->
    <div class="bg-sghi-teal text-white text-center text-sm py-2.5 px-4">
      <span class="opacity-90">Besoin d'un rendez-vous ?</span>
      <router-link to="/rendez-vous" class="font-semibold underline underline-offset-2 ml-2 hover:text-sghi-teal-light">
        Réservez en ligne
      </router-link>
      <span class="hidden sm:inline opacity-70 mx-2">·</span>
      <span class="hidden sm:inline opacity-90">Urgences 24h/24</span>
    </div>

    <!-- Hero — messages d'accueil (inspiré par l'esprit accueillant des cliniques de référence) -->
    <section class="relative overflow-hidden bg-gradient-to-br from-[#0a4a42] via-sghi-teal to-[#063830] text-white min-h-[420px] md:min-h-[480px] flex items-center">
      <div class="absolute inset-0 sghi-pattern opacity-[0.06]"></div>
      <div class="absolute top-0 right-0 w-2/3 h-full bg-gradient-to-l from-sghi-teal-light/10 to-transparent"></div>
      <div class="absolute -bottom-20 -left-20 w-80 h-80 rounded-full bg-white/5 blur-3xl"></div>

      <div class="relative w-full max-w-6xl mx-auto px-4 sm:px-6 py-14 md:py-20">
        <Transition name="hero-fade" mode="out-in">
          <div :key="activeSlide" class="max-w-2xl">
            <p class="text-sghi-teal-light/90 text-sm font-semibold tracking-widest uppercase mb-3">
              {{ slides[activeSlide].eyebrow }}
            </p>
            <h1 class="font-display text-3xl sm:text-4xl md:text-5xl font-bold leading-[1.12] tracking-tight">
              {{ slides[activeSlide].title }}
            </h1>
            <p class="mt-5 text-base md:text-lg text-white/80 leading-relaxed max-w-xl">
              {{ slides[activeSlide].subtitle }}
            </p>
            <div class="mt-8 flex flex-wrap gap-3">
              <router-link
                :to="slides[activeSlide].ctaTo"
                class="sghi-btn-primary !bg-white !text-sghi-teal !shadow-lg"
              >
                <span class="material-symbols-outlined text-lg">{{ slides[activeSlide].ctaIcon }}</span>
                {{ slides[activeSlide].ctaLabel }}
              </router-link>
              <router-link
                to="/medecins"
                class="inline-flex items-center gap-2 px-5 py-2.5 rounded-full border border-white/35 text-sm font-semibold hover:bg-white/10 transition"
              >
                Découvrir nos médecins
              </router-link>
            </div>
          </div>
        </Transition>

        <div class="flex gap-2 mt-10">
          <button
            v-for="(_, i) in slides"
            :key="i"
            type="button"
            :aria-label="`Slide ${i + 1}`"
            class="h-1.5 rounded-full transition-all duration-300"
            :class="i === activeSlide ? 'w-8 bg-white' : 'w-3 bg-white/40 hover:bg-white/60'"
            @click="activeSlide = i"
          />
        </div>
      </div>
    </section>

    <!-- Message de bienvenue -->
    <section class="bg-white border-b border-sghi-border">
      <div class="max-w-6xl mx-auto px-4 sm:px-6 py-14 md:py-18">
        <div class="grid lg:grid-cols-2 gap-10 lg:gap-14 items-center">
          <div>
            <p class="text-sghi-teal font-semibold text-sm uppercase tracking-wider mb-2">Bienvenue</p>
            <h2 class="font-display text-2xl md:text-3xl font-bold text-sghi-ink leading-snug">
              À {{ siteName }},<br />votre santé est notre priorité
            </h2>
            <p class="mt-5 text-sghi-muted leading-relaxed">
              Que vous soyez <strong class="text-sghi-ink font-medium">patient</strong>,
              <strong class="text-sghi-ink font-medium">proche d'un patient</strong> ou simple
              <strong class="text-sghi-ink font-medium">visiteur</strong>, ce site vous guide avec clarté :
              consulter nos services, prendre rendez-vous ou préparer votre venue au CHU de Brazzaville.
            </p>
            <p class="mt-4 text-sghi-muted leading-relaxed text-sm">
              Notre équipe médicale et paramédicale vous accompagne à chaque étape — de la consultation
              à la sortie — avec sérieux, confidentialité et une prise en charge de qualité.
            </p>
          </div>
          <div class="grid grid-cols-2 gap-3">
            <div
              v-for="v in values"
              :key="v.label"
              class="sghi-card p-4 flex flex-col gap-2"
            >
              <span class="material-symbols-outlined text-sghi-teal text-2xl">{{ v.icon }}</span>
              <p class="font-display font-semibold text-sm text-sghi-ink">{{ v.label }}</p>
              <p class="text-xs text-sghi-muted leading-relaxed">{{ v.desc }}</p>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- Spécialités -->
    <section class="py-14 md:py-18 bg-sghi-cream sghi-pattern">
      <div class="max-w-6xl mx-auto px-4 sm:px-6">
        <div class="text-center mb-10">
          <h2 class="font-display text-2xl md:text-3xl font-bold text-sghi-ink">Nos spécialités</h2>
          <p class="mt-2 text-sghi-muted max-w-lg mx-auto text-sm md:text-base">
            Une offre de soins complète pour répondre aux besoins de santé des familles congolaises.
          </p>
        </div>
        <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-3">
          <div
            v-for="sp in specialties"
            :key="sp"
            class="sghi-card px-4 py-3.5 text-center hover:border-sghi-teal-light/40 transition"
          >
            <span class="material-symbols-outlined text-sghi-teal text-xl mb-1">{{ specialtyIcon(sp) }}</span>
            <p class="text-xs sm:text-sm font-semibold text-sghi-ink leading-tight">{{ sp }}</p>
          </div>
        </div>
        <p class="text-center mt-6">
          <router-link to="/medecins" class="text-sghi-teal font-semibold text-sm hover:underline">
            Trouver un médecin par spécialité →
          </router-link>
        </p>
      </div>
    </section>

    <!-- Départements / services -->
    <section id="services" class="py-14 md:py-18 bg-white">
      <div class="max-w-6xl mx-auto px-4 sm:px-6">
        <div class="text-center mb-10">
          <h2 class="font-display text-2xl md:text-3xl font-bold text-sghi-ink">Nos services</h2>
          <p class="mt-2 text-sghi-muted">Des équipes dédiées, disponibles pour vous et vos proches</p>
        </div>
        <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-5">
          <router-link
            v-for="d in departments"
            :key="d.title"
            :to="d.to"
            class="group sghi-card sghi-card-hover overflow-hidden block"
          >
            <div class="h-28 bg-gradient-to-br from-sghi-teal-soft to-sghi-sand flex items-center justify-center">
              <span class="material-symbols-outlined text-5xl text-sghi-teal/40 group-hover:text-sghi-teal group-hover:scale-105 transition">{{ d.icon }}</span>
            </div>
            <div class="p-5">
              <h3 class="font-display font-semibold text-sghi-ink">{{ d.title }}</h3>
              <p class="mt-2 text-sm text-sghi-muted leading-relaxed">{{ d.desc }}</p>
              <span class="inline-flex items-center gap-1 mt-3 text-sm font-semibold text-sghi-teal">
                En savoir plus <span class="material-symbols-outlined text-base">arrow_forward</span>
              </span>
            </div>
          </router-link>
        </div>
      </div>
    </section>

    <!-- Parcours patient -->
    <section class="py-14 md:py-18 bg-sghi-sand/50 border-y border-sghi-border">
      <div class="max-w-6xl mx-auto px-4 sm:px-6">
        <div class="text-center mb-12">
          <h2 class="font-display text-2xl md:text-3xl font-bold text-sghi-ink">Votre parcours chez nous</h2>
          <p class="mt-2 text-sghi-muted max-w-xl mx-auto">
            De votre arrivée à votre sortie, nous vous expliquons chaque étape pour un séjour serein.
          </p>
        </div>
        <div class="grid md:grid-cols-2 lg:grid-cols-4 gap-5">
          <article
            v-for="(step, i) in journey"
            :key="step.title"
            class="sghi-card p-4 sm:p-4 sm:p-6 relative"
          >
            <span class="absolute top-4 right-4 font-display text-4xl font-bold text-sghi-teal/10">{{ i + 1 }}</span>
            <span class="material-symbols-outlined text-sghi-teal text-3xl">{{ step.icon }}</span>
            <h3 class="font-display font-semibold text-sghi-ink mt-4">{{ step.title }}</h3>
            <p class="mt-2 text-sm text-sghi-muted leading-relaxed">{{ step.desc }}</p>
            <router-link v-if="step.to" :to="step.to" class="inline-block mt-4 text-sm font-semibold text-sghi-teal hover:underline">
              {{ step.link }} →
            </router-link>
          </article>
        </div>
      </div>
    </section>

    <!-- Chiffres clés — dynamiques, dérivés des données réelles chargées -->
    <section class="py-10 bg-sghi-cream border-y border-sghi-border">
      <div class="max-w-6xl mx-auto px-4 sm:px-6 grid grid-cols-2 sm:grid-cols-4 gap-4">
        <div v-for="stat in liveStats" :key="stat.label" class="text-center">
          <p class="font-display text-3xl md:text-4xl font-bold text-sghi-teal tabular-nums">
            {{ stat.display }}
          </p>
          <p class="mt-1 text-xs sm:text-sm text-sghi-muted font-medium">{{ stat.label }}</p>
        </div>
      </div>
    </section>

    <!-- Médecins — carrousel défilant en continu -->
    <section class="py-14 md:py-18 bg-white overflow-hidden">
      <div class="max-w-6xl mx-auto px-4 sm:px-6">
        <div class="flex flex-col sm:flex-row sm:items-end justify-between gap-4 mb-8">
          <div>
            <h2 class="font-display text-2xl md:text-3xl font-bold text-sghi-ink">Notre équipe médicale</h2>
            <p class="mt-2 text-sghi-muted">Des praticiens qualifiés, à votre écoute</p>
          </div>
          <router-link to="/medecins" class="sghi-btn-ghost text-sm">Voir tout l'annuaire</router-link>
        </div>
      </div>

      <div v-if="doctors.length" class="relative">
        <!-- Voiles de fondu sur les bords pour un défilement propre -->
        <div class="pointer-events-none absolute inset-y-0 left-0 w-12 sm:w-24 bg-gradient-to-r from-white to-transparent z-10"></div>
        <div class="pointer-events-none absolute inset-y-0 right-0 w-12 sm:w-24 bg-gradient-to-l from-white to-transparent z-10"></div>

        <div
          class="flex gap-4 px-4 sm:px-6 doctor-marquee"
          :class="{ 'pause-marquee': carouselPaused }"
          @mouseenter="carouselPaused = true"
          @mouseleave="carouselPaused = false"
        >
          <!-- La liste est dupliquée pour un défilement en boucle continue et sans coupure -->
          <div
            v-for="(m, i) in [...doctors, ...doctors]"
            :key="`${m.id}-${i}`"
            class="sghi-card sghi-card-hover p-5 flex-shrink-0 w-60 sm:w-64"
          >
            <div class="w-14 h-14 rounded-xl bg-gradient-to-br from-sghi-teal to-[#0a4a42] text-white flex items-center justify-center text-lg font-bold font-display">
              {{ m.prenom?.[0] }}{{ m.nom?.[0] }}
            </div>
            <p class="mt-4 text-[10px] font-bold uppercase tracking-wider text-sghi-sage">{{ m.specialite }}</p>
            <h3 class="font-display font-semibold text-sghi-ink">Dr {{ m.nom }} {{ m.prenom }}</h3>
            <router-link :to="`/rendez-vous?medecin_id=${m.id}`" class="sghi-btn-primary mt-4 !text-sm !py-2 w-full">
              Prendre rendez-vous
            </router-link>
          </div>
        </div>
      </div>
      <p v-else-if="doctorsError" class="text-sghi-muted text-center py-8">
        L'équipe médicale n'a pas pu être chargée.
        <router-link to="/medecins" class="text-sghi-teal font-semibold hover:underline">Voir l'annuaire complet →</router-link>
      </p>
      <p v-else class="text-sghi-muted text-center py-8">Chargement de l'équipe médicale...</p>
    </section>

    <!-- Contact & écoute -->
    <section class="py-14 bg-sghi-teal text-white">
      <div class="max-w-6xl mx-auto px-4 sm:px-6 grid md:grid-cols-3 gap-10">
        <div>
          <h3 class="font-display font-bold text-lg mb-3">Nous contacter</h3>
          <p class="text-white/75 text-sm leading-relaxed">
            {{ siteAddress }}
          </p>
          <p class="mt-3 text-sm text-white/90 font-medium">{{ sitePhone }}</p>
        </div>
        <div>
          <h3 class="font-display font-bold text-lg mb-3">Horaires de visite</h3>
          <p class="text-white/75 text-sm">Lundi – Vendredi : 7h – 20h</p>
          <p class="text-white/75 text-sm mt-1">Samedi : 8h – 14h</p>
          <p class="text-sghi-teal-light text-sm mt-2 font-semibold">Urgences : 24h/24</p>
        </div>
        <div>
          <h3 class="font-display font-bold text-lg mb-3">À votre écoute</h3>
          <div class="flex flex-col gap-2">
            <router-link to="/rendez-vous" class="text-sm font-semibold hover:text-sghi-teal-light transition">→ Prendre rendez-vous</router-link>
            <router-link to="/register" class="text-sm font-semibold hover:text-sghi-teal-light transition">→ Créer mon espace patient</router-link>
            <router-link to="/login" class="text-sm text-white/80 hover:text-white transition">→ Connexion</router-link>
          </div>
        </div>
      </div>
    </section>

    <!-- CTA final -->
    <section class="py-12 px-4 sm:px-6">
      <div class="max-w-3xl mx-auto sghi-card p-8 md:p-10 text-center border-sghi-teal/20">
        <h2 class="font-display text-xl md:text-2xl font-bold text-sghi-ink">
          Vous êtes patient ou futur patient ?
        </h2>
        <p class="mt-3 text-sghi-muted text-sm md:text-base">
          Créez votre espace en quelques minutes pour confirmer vos rendez-vous, suivre vos analyses et gérer vos factures en toute sécurité.
        </p>
        <div class="mt-6 flex flex-wrap justify-center gap-3">
          <router-link to="/register" class="sghi-btn-primary">Créer mon compte gratuit</router-link>
          <router-link to="/login" class="sghi-btn-ghost">J'ai déjà un compte</router-link>
        </div>
      </div>
    </section>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { getPublicDoctors, getSettings, getPublicStats } from '../api'

const siteName = ref('SGHI Medical')
const siteAddress = ref('CHU — Brazzaville, République du Congo')
const sitePhone = ref('Accueil & rendez-vous en ligne')
const doctors = ref([])
const doctorsError = ref(false)
const activeSlide = ref(0)
const carouselPaused = ref(false)
let slideTimer = null

const slides = [
  {
    eyebrow: 'Bienvenue',
    title: 'Un accueil chaleureux pour chaque patient',
    subtitle: 'Nous vous recevons avec attention et respect, que vous veniez pour une consultation, un examen ou accompagner un proche.',
    ctaLabel: 'Prendre rendez-vous',
    ctaIcon: 'calendar_month',
    ctaTo: '/rendez-vous',
  },
  {
    eyebrow: 'Sérénité & soins',
    title: 'Un parcours de soins clair et rassurant',
    subtitle: 'De l\'admission à la sortie, nos équipes médicales veillent à votre bien-être avec des protocoles de qualité reconnus.',
    ctaLabel: 'Nos services',
    ctaIcon: 'medical_services',
    ctaTo: '/medecins',
  },
  {
    eyebrow: 'Prévenir & guérir',
    title: 'Laboratoire, imagerie et suivi personnalisé',
    subtitle: 'Des examens fiables et des résultats accessibles sur votre espace patient dès leur publication par le CHU.',
    ctaLabel: 'Pharmacie en ligne',
    ctaIcon: 'medication',
    ctaTo: '/pharmacie-boutique',
  },
]

const values = [
  { icon: 'lock', label: 'Confidentialité', desc: 'Vos données médicales sont protégées.' },
  { icon: 'schedule', label: 'Disponibilité', desc: 'Des créneaux et une équipe à votre écoute.' },
  { icon: 'sync', label: 'Continuité', desc: 'Un suivi cohérent tout au long du parcours.' },
  { icon: 'cleaning_services', label: 'Hygiène', desc: 'Des standards rigoureux à chaque étape.' },
  { icon: 'verified', label: 'Qualité', desc: 'Des soins conformes aux exigences du CHU.' },
  { icon: 'favorite', label: 'Humanité', desc: 'Une relation de confiance avec nos patients.' },
]

const specialties = [
  'Médecine générale', 'Cardiologie', 'Pédiatrie', 'Gynécologie',
  'Laboratoire', 'Imagerie médicale', 'Urgences', 'Pharmacie',
  'Hospitalisation', 'Chirurgie', 'ORL', 'Pneumologie',
]

const specialtyIcons = {
  'Médecine générale': 'stethoscope',
  'Cardiologie': 'cardiology',
  'Pédiatrie': 'child_care',
  'Gynécologie': 'pregnant_woman',
  'Laboratoire': 'science',
  'Imagerie médicale': 'radiology',
  'Urgences': 'emergency',
  'Pharmacie': 'medication',
  'Hospitalisation': 'local_hospital',
  'Chirurgie': 'surgical',
  'ORL': 'hearing',
  'Pneumologie': 'pulmonology',
}

const specialtyIcon = (name) => specialtyIcons[name] || 'medical_services'

const departments = [
  { title: 'Consultations', desc: 'Médecins spécialistes, diagnostics précis et orientation adaptée.', icon: 'stethoscope', to: '/medecins' },
  { title: 'Urgences', desc: 'Prise en charge immédiate 24h/24 par une équipe réactive.', icon: 'emergency', to: '/rendez-vous' },
  { title: 'Laboratoire', desc: 'Analyses biologiques avec résultats sur votre espace patient.', icon: 'science', to: '/login' },
  { title: 'Pharmacie', desc: 'Médicaments certifiés, commande en ligne et retrait au CHU.', icon: 'medication', to: '/pharmacie-boutique' },
  { title: 'Hospitalisation', desc: 'Chambres équipées et suivi infirmier continu.', icon: 'local_hospital', to: '/accueil' },
  { title: 'Facturation', desc: 'Consultez et réglez vos factures en toute transparence.', icon: 'receipt_long', to: '/login' },
]

const journey = [
  {
    title: 'Votre consultation',
    desc: 'Prenez rendez-vous en ligne ou à l\'accueil. Un médecin vous reçoit et établit un diagnostic.',
    icon: 'event_available',
    to: '/rendez-vous',
    link: 'Réserver',
  },
  {
    title: 'Votre prise en charge',
    desc: 'Examens, hospitalisation ou traitement : chaque étape est expliquée par notre équipe.',
    icon: 'health_and_safety',
    to: null,
    link: null,
  },
  {
    title: 'Votre suivi',
    desc: 'Résultats labo, ordonnances et messages : restez informé via votre espace patient.',
    icon: 'monitor_heart',
    to: '/login',
    link: 'Mon espace',
  },
  {
    title: 'Votre sortie',
    desc: 'Le personnel médical valide votre sortie et vous remet les documents utiles.',
    icon: 'logout',
    to: null,
    link: null,
  },
]

// Chiffres clés affichés dans la bande "dynamique" — dérivés des vraies données
// chargées (médecins, spécialités, services, patients). Le compte de patients
// vient de /public/stats (comptage réel en base), jamais d'une valeur inventée.
const animatedCount = ref(0)
const realPatientCount = ref(null)
const liveStats = computed(() => [
  { label: 'Médecins disponibles', display: doctors.value.length },
  { label: 'Spécialités couvertes', display: new Set(doctors.value.map(d => d.specialite).filter(Boolean)).size },
  { label: 'Services hospitaliers', display: departments.length },
  {
    label: 'Patients suivis',
    display: realPatientCount.value === null
      ? '…'
      : animatedCount.value.toLocaleString('fr-FR'),
  },
])

// Anime le compteur jusqu'à la vraie valeur reçue du backend (effet visuel,
// mais la valeur finale affichée est toujours la donnée réelle, jamais inventée).
const animateCounter = (target, duration = 1400) => {
  const start = performance.now()
  const step = (now) => {
    const progress = Math.min((now - start) / duration, 1)
    animatedCount.value = Math.round(target * (1 - Math.pow(1 - progress, 3)))
    if (progress < 1) requestAnimationFrame(step)
  }
  requestAnimationFrame(step)
}

onMounted(async () => {
  slideTimer = setInterval(() => {
    activeSlide.value = (activeSlide.value + 1) % slides.length
  }, 6000)

  try {
    const s = await getSettings()
    siteName.value = s.nom_site || siteName.value
    if (s.adresse_siege) siteAddress.value = s.adresse_siege
    if (s.telephone_contact) sitePhone.value = `Tél. : ${s.telephone_contact}`
  } catch (e) {
    console.warn('HomeLanding: paramètres du site indisponibles, valeurs par défaut conservées.', e)
  }
  try {
    doctors.value = await getPublicDoctors()
  } catch (e) {
    doctorsError.value = true
    console.warn('HomeLanding: liste des médecins indisponible.', e)
  }
  try {
    const stats = await getPublicStats()
    realPatientCount.value = stats.patients_suivis ?? 0
    animateCounter(realPatientCount.value)
  } catch (e) {
    realPatientCount.value = 0
    console.warn('HomeLanding: statistiques publiques indisponibles.', e)
  }
})

onUnmounted(() => {
  if (slideTimer) clearInterval(slideTimer)
})
</script>

<style scoped>
.hero-fade-enter-active,
.hero-fade-leave-active {
  transition: opacity 0.5s ease, transform 0.5s ease;
}
.hero-fade-enter-from {
  opacity: 0;
  transform: translateY(12px);
}
.hero-fade-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

/* Carrousel médecins — défilement continu, en boucle, mis en pause au survol */
.doctor-marquee {
  animation: doctor-scroll 28s linear infinite;
  width: max-content;
}
.doctor-marquee.pause-marquee {
  animation-play-state: paused;
}
@keyframes doctor-scroll {
  from { transform: translateX(0); }
  to { transform: translateX(-50%); }
}
@media (prefers-reduced-motion: reduce) {
  .doctor-marquee {
    animation: none;
  }
}
</style>
