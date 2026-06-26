<template>
  <section class="w-full space-y-4">
    <div>
      <h2 class="text-2xl font-bold text-sghi-ink">{{ isMedecin ? 'Messages patients' : 'Messagerie médicale' }}</h2>
      <p class="text-sm text-sghi-muted mt-1">
        {{ isMedecin ? 'Répondez aux questions de vos patients.' : 'Échangez avec un médecin de l\'annuaire.' }}
      </p>
    </div>

    <div v-if="!isMedecin" class="flex gap-2">
      <select v-model="newConv.medecin_id" class="flex-1 border border-sghi-border rounded-lg px-3 py-2">
        <option value="">Choisir un médecin</option>
        <option v-for="m in doctors" :key="m.id" :value="m.id">Dr {{ m.nom }} {{ m.prenom }}</option>
      </select>
      <button type="button" class="sghi-btn-primary !py-2.5" @click="startConversation">Nouveau fil</button>
    </div>

    <div class="grid gap-4 lg:grid-cols-3">
      <div class="lg:col-span-1 border border-sghi-border rounded-xl bg-white divide-y max-h-[28rem] overflow-y-auto">
        <p v-if="!conversations.length" class="p-4 text-sm text-sghi-muted text-center">Aucune conversation</p>
        <button
          v-for="c in conversations"
          :key="c.id"
          type="button"
          class="w-full text-left p-3 text-sm hover:bg-sghi-sand/60 transition"
          :class="active?.id === c.id ? 'bg-sghi-teal-soft' : ''"
          @click="selectConv(c)"
        >
          <p class="font-medium text-sghi-ink">
            {{ isMedecin ? c.patient : (c.medecin || c.sujet) }}
          </p>
          <p class="text-xs text-sghi-muted truncate">{{ c.dernier_message || c.sujet }}</p>
        </button>
      </div>

      <div class="lg:col-span-2 border border-sghi-border rounded-xl bg-white flex flex-col min-h-[28rem]">
        <div v-if="!active" class="flex-1 flex items-center justify-center text-sghi-muted text-sm p-8">
          Sélectionnez une conversation
        </div>
        <template v-else>
          <div class="border-b border-sghi-border px-4 py-3">
            <p class="font-semibold">{{ isMedecin ? active.patient : active.medecin }}</p>
            <p class="text-xs text-sghi-muted">{{ active.sujet }}</p>
          </div>
          <div class="flex-1 overflow-y-auto p-4 space-y-2">
            <div
              v-for="m in messages"
              :key="m.id"
              :class="isMine(m) ? 'text-right' : 'text-left'"
            >
              <span
                class="inline-block max-w-[85%] px-3 py-2 rounded-xl text-sm"
                :class="isMine(m) ? 'bg-sghi-teal text-white' : 'bg-sghi-sand text-sghi-ink'"
              >
                {{ m.contenu }}
              </span>
            </div>
          </div>
          <form class="border-t border-sghi-border p-3 flex gap-2" @submit.prevent="send">
            <input
              v-model="draft"
              class="flex-1 border border-sghi-border rounded-lg px-3 py-2"
              placeholder="Votre message..."
            />
            <button type="submit" class="sghi-btn-primary !py-2.5">Envoyer</button>
          </form>
        </template>
      </div>
    </div>
  </section>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import {
  getConversations, creerConversation, envoyerMessage, getMessages, getPublicDoctors,
} from '../api'
import { getUserRole } from '../utils/auth'

const isMedecin = computed(() => getUserRole() === 'MEDECIN')
const conversations = ref([])
const messages = ref([])
const doctors = ref([])
const active = ref(null)
const draft = ref('')
const newConv = ref({ medecin_id: '' })

const isMine = (m) => {
  if (isMedecin.value) return m.expediteur !== 'patient'
  return m.expediteur === 'patient'
}

const load = async () => {
  try {
    const data = await getConversations()
    conversations.value = Array.isArray(data) ? data : []
  } catch {
    conversations.value = []
  }
}

const selectConv = async (c) => {
  active.value = c
  try {
    messages.value = await getMessages(c.id)
  } catch {
    messages.value = []
  }
}

const startConversation = async () => {
  if (!newConv.value.medecin_id) return
  const res = await creerConversation(Number(newConv.value.medecin_id))
  await load()
  if (res.id) {
    const conv = conversations.value.find((x) => x.id === res.id) || {
      id: res.id,
      sujet: 'Question médicale',
    }
    await selectConv(conv)
  }
}

const send = async () => {
  if (!draft.value.trim() || !active.value) return
  await envoyerMessage(active.value.id, draft.value.trim())
  draft.value = ''
  messages.value = await getMessages(active.value.id)
}

onMounted(async () => {
  if (!isMedecin.value) {
    try {
      doctors.value = await getPublicDoctors()
    } catch {
      doctors.value = []
    }
  }
  await load()
})
</script>
