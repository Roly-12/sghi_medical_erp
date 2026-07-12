<template>
  <div class="space-y-8">
    <div>
      <h2 class="text-2xl font-semibold text-sghi-ink font-display">Utilisateurs & accès</h2>
      <p class="text-sm text-sghi-muted">Créer des comptes, attribuer rôles et mots de passe, traiter les demandes de réinitialisation personnel.</p>
    </div>

    <!-- Date et heure -->
    <div class="text-center text-sm text-slate-500 bg-white rounded-lg p-2 border">
      {{ currentDateTime }}
    </div>

    <section v-if="passwordRequests.length" class="rounded-2xl border border-amber-200 bg-amber-50/80 p-5">
      <h3 class="font-semibold text-amber-900 mb-3">Demandes mot de passe personnel ({{ passwordRequests.length }})</h3>
      <div class="space-y-3">
        <div v-for="req in passwordRequests" :key="req.id" class="flex flex-wrap items-end gap-3 bg-white rounded-xl p-4 border border-amber-100">
          <div class="flex-1 min-w-52">
            <p class="font-medium">{{ req.username }}</p>
            <p class="text-xs text-sghi-muted">{{ req.message }} — {{ formatDate(req.created_at) }}</p>
          </div>
          <PasswordInput v-model="resetPasswords[req.id]" input-class="sghi-input py-2! max-w-44" placeholder="Nouveau mot de passe" />
          <button type="button" class="sghi-btn-primary py-2! text-sm!" @click="resolveRequest(req.id, false)">Valider & notifier</button>
          <button type="button" class="rounded-xl border px-3 py-2 text-sm text-red-600" @click="resolveRequest(req.id, true)">Refuser</button>
        </div>
      </div>
    </section>

    <section class="sghi-card p-4 sm:p-6">
      <h3 class="font-semibold mb-4">Nouvel utilisateur</h3>
      <form @submit.prevent="createUser" class="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
        <input v-model="form.email" type="email" class="sghi-input" placeholder="Email (identifiant)" required />
        <PasswordInput v-model="form.password" placeholder="Mot de passe" required />
        <select v-model="form.role" class="sghi-input">
          <option v-for="r in roleOptions" :key="r.value" :value="r.value">{{ r.label }}</option>
        </select>
        <input v-model="form.first_name" type="text" class="sghi-input" placeholder="Prénom" />
        <input v-model="form.last_name" type="text" class="sghi-input" placeholder="Nom" />
        <input v-if="form.role === 'MEDECIN'" v-model="form.specialite" type="text" class="sghi-input" placeholder="Spécialité" />
        <!-- ⬇️ AJOUT : Upload photo -->
        <div class="md:col-span-2 lg:col-span-3">
          <label class="text-sm text-sghi-muted">Photo de profil</label>
          <input type="file" ref="photoInput" accept="image/*" class="sghi-input" @change="handlePhotoChange" />
          <div v-if="form.photoPreview" class="mt-2">
            <img :src="form.photoPreview" class="w-16 h-16 rounded-full object-cover" alt="Aperçu" />
          </div>
        </div>
        <label class="flex items-center gap-2 text-sm md:col-span-2">
          <input v-model="form.show_popup_on_login" type="checkbox" class="rounded" />
          Afficher identifiants en popup à la prochaine connexion staff
        </label>
        <button type="submit" class="sghi-btn-primary md:col-span-1" :disabled="saving">Créer</button>
      </form>
    </section>

    <section class="sghi-card overflow-hidden">
      <div class="p-4 border-b border-sghi-border flex justify-between items-center">
        <h3 class="font-semibold">Comptes ({{ users.length }})</h3>
        <button type="button" class="text-sm text-sghi-teal" @click="load">Actualiser</button>
      </div>
      <div v-if="loading" class="p-8 text-center text-sghi-muted">Chargement...</div>
      <div v-else class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-sghi-sand/50 text-left">
            <tr>
              <th class="p-3">Photo</th>
              <th class="p-3">Identifiant</th>
              <th class="p-3">Nom</th>
              <th class="p-3">Rôle</th>
              <th class="p-3">Mot de passe</th>
              <th class="p-3">Actif</th>
              <th class="p-3">Actions</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="u in users" :key="u.id" class="border-t border-sghi-border/60">
              <td class="p-3">
                <div class="w-10 h-10 rounded-full bg-slate-100 flex items-center justify-center overflow-hidden">
                  <img v-if="u.photo" :src="u.photo" alt="Photo" class="w-full h-full object-cover" />
                  <span v-else class="material-symbols-outlined text-slate-400">person</span>
                </div>
              </td>
              <td class="p-3 font-mono text-xs">{{ u.username }}</td>
              <td class="p-3">{{ u.first_name }} {{ u.last_name }}</td>
              <td class="p-3">
                <select v-if="editId === u.id" v-model="editForm.role" class="sghi-input py-1! text-xs">
                  <option v-for="r in roleOptions" :key="r.value" :value="r.value">{{ r.label }}</option>
                </select>
                <span v-else>{{ roleLabel(u.role) }}</span>
              </td>
              <td class="p-3 font-mono text-xs">
                <PasswordInput v-if="editId === u.id" v-model="editForm.password" input-class="sghi-input py-1!" placeholder="Nouveau MDP" />
                <span v-else>{{ u.password_visible || '—' }}</span>
              </td>
              <td class="p-3">
                <span :class="u.is_active ? 'text-green-700' : 'text-red-600'">{{ u.is_active ? 'Oui' : 'Non' }}</span>
              </td>
              <td class="p-3 space-x-2 whitespace-nowrap">
                <template v-if="editId === u.id">
                  <button type="button" class="text-sghi-teal text-xs font-semibold" @click="saveEdit(u)">Enregistrer</button>
                  <button type="button" class="text-xs" @click="editId = null">Annuler</button>
                </template>
                <template v-else>
                  <button type="button" class="text-sghi-teal text-xs" @click="startEdit(u)">Modifier</button>
                  <button
                    v-if="u.id !== currentUserId"
                    type="button"
                    class="text-red-600 text-xs"
                    @click="removeUser(u)"
                  >Supprimer</button>
                  <span v-else class="text-xs text-sghi-muted">(vous)</span>
                </template>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </section>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onUnmounted } from 'vue'
import {
  getAdminUsers, createAdminUser, updateAdminUser, deleteAdminUser,
  getPasswordRequests, resolvePasswordRequest,
} from '../api'
import { getCurrentUser } from '../utils/auth'
import { notifySuccess, notifyError, confirmAction } from '../utils/notify'
import PasswordInput from '../components/PasswordInput.vue'

const users = ref([])
const passwordRequests = ref([])
const loading = ref(true)
const saving = ref(false)
const editId = ref(null)
const editForm = ref({})
const resetPasswords = ref({})
const photoInput = ref(null)
const currentDateTime = ref('')
let interval = null

const roleOptions = [
  { value: 'ADMIN', label: 'Administrateur' },
  { value: 'SECRETAIRE', label: 'Secrétaire' },
  { value: 'MEDECIN', label: 'Médecin' },
  { value: 'INFIRMIER', label: 'Infirmier' },
  { value: 'PHARMACIEN', label: 'Pharmacien' },
  { value: 'LABORANTIN', label: 'Laborantin' },
  { value: 'BIOLOGISTE', label: 'Biologiste' },
  { value: 'COMPTABLE', label: 'Comptable' },
  { value: 'PATIENT', label: 'Patient' },
]

const form = ref({
  email: '',
  password: '',
  role: 'SECRETAIRE',
  first_name: '',
  last_name: '',
  specialite: 'Médecine générale',
  show_popup_on_login: true,
  photo: null,
  photoPreview: null,
})

const currentUserId = computed(() => getCurrentUser()?.id)

const roleLabel = (code) => roleOptions.find((r) => r.value === code)?.label || code

const formatDate = (iso) => {
  try { return new Date(iso).toLocaleString('fr-FR') } catch { return iso }
}

const updateDateTime = () => {
  const now = new Date()
  currentDateTime.value = now.toLocaleString('fr-FR', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit'
  })
}

const handlePhotoChange = (e) => {
  const file = e.target.files[0]
  if (file) {
    form.value.photo = file
    form.value.photoPreview = URL.createObjectURL(file)
  }
}

const load = async () => {
  loading.value = true
  try {
    const [u, pr] = await Promise.all([
      getAdminUsers(),
      getPasswordRequests('pending'),
    ])
    users.value = Array.isArray(u) ? u : []
    passwordRequests.value = Array.isArray(pr) ? pr : []
  } catch (e) {
    notifyError(e.error || 'Impossible de charger les utilisateurs')
  } finally {
    loading.value = false
  }
}

const createUser = async () => {
  saving.value = true
  try {
    const payload = { ...form.value }
    // Ne pas envoyer photo dans le JSON, gérer séparément
    await createAdminUser(payload)
    notifySuccess('Utilisateur créé')
    form.value = { ...form.value, email: '', password: '', first_name: '', last_name: '', photo: null, photoPreview: null }
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur création')
  } finally {
    saving.value = false
  }
}

const startEdit = (u) => {
  editId.value = u.id
  editForm.value = { role: u.role, password: '' }
}

const saveEdit = async (u) => {
  try {
    const payload = { role: editForm.value.role }
    if (editForm.value.password) {
      payload.password = editForm.value.password
      payload.show_popup_on_login = true
    }
    await updateAdminUser(u.id, payload)
    notifySuccess('Utilisateur mis à jour')
    editId.value = null
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur mise à jour')
  }
}

const removeUser = async (u) => {
  if (!await confirmAction('Cette action est irréversible.', { title: `Supprimer ${u.username} ?`, confirmLabel: 'Supprimer', variant: 'danger' })) return
  try {
    await deleteAdminUser(u.id)
    notifySuccess('Utilisateur supprimé')
    await load()
  } catch (e) {
    notifyError(e.error || 'Suppression impossible')
  }
}

const resolveRequest = async (id, reject) => {
  try {
    if (reject) {
      await resolvePasswordRequest(id, { reject: true, new_password: '' })
      notifySuccess('Demande refusée')
    } else {
      const pwd = resetPasswords.value[id]?.trim()
      if (!pwd || pwd.length < 6) {
        notifyError('Saisissez un mot de passe (min. 6 caractères)')
        return
      }
      await resolvePasswordRequest(id, { new_password: pwd, show_popup_on_login: true })
      notifySuccess('Mot de passe défini — popup à la prochaine connexion staff')
    }
    await load()
  } catch (e) {
    notifyError(e.error || 'Erreur traitement demande')
  }
}

onMounted(() => {
  load()
  updateDateTime()
  interval = setInterval(updateDateTime, 1000)
})

onUnmounted(() => {
  if (interval) clearInterval(interval)
})
</script>