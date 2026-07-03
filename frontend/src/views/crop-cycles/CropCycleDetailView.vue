<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { ArrowLeft, ClipboardCheck, Microscope, ShieldCheck, Sprout } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import LoadingPanel from '@/components/common/LoadingPanel.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import type { CropCycleResponse, FieldResponse, ScoutingSessionResponse, StewardshipPlan } from '@/types/domain';
import { formatDate, formatDateTime } from '@/utils/format';

const route = useRoute();
const router = useRouter();
const catalog = useCatalogStore();
const cycle = ref<CropCycleResponse | null>(null);
const field = ref<FieldResponse | null>(null);
const sessions = ref<ScoutingSessionResponse[]>([]);
const plans = ref<StewardshipPlan[]>([]);
const isLoading = ref(true);
const id = computed(() => String(route.params.cycleId));

onMounted(async () => {
  try {
    cycle.value = await api.getCropCycle(id.value);
    [field.value, sessions.value, plans.value] = await Promise.all([
      api.getField(cycle.value.field_id),
      api.listScoutingSessions(cycle.value.id),
      api.listStewardshipPlans(cycle.value.id),
    ]);
    await catalog.load(cycle.value.crop_id);
  } finally { isLoading.value = false; }
});
</script>

<template>
  <div class="app-page">
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <template v-else-if="cycle">
      <header class="page-header"><div><button class="back-link" type="button" @click="router.push('/app/crop-cycles')"><ArrowLeft :size="16" /> Ciclos</button><span class="page-kicker"><Sprout :size="15" /> {{ field?.name }}</span><h1 class="page-title">Safra {{ cycle.season_code }}</h1><p class="page-description">Contexto agronômico usado pelo scouting, stewardship e Auditor Técnico.</p></div><StatusBadge :status="cycle.status" /></header>
      <section class="grid grid-4 summary-grid">
        <article class="card summary-box"><span>Cultivar</span><strong>{{ catalog.cultivarName(cycle.cultivar_id) }}</strong><small>{{ cycle.cultivar_verification }}</small></article>
        <article class="card summary-box"><span>Tecnologia</span><strong>{{ catalog.stackName(cycle.technology_stack_id) }}</strong><small>{{ cycle.stack_verification }}</small></article>
        <article class="card summary-box"><span>Plantio</span><strong>{{ formatDate(cycle.planting_date) }}</strong><small>Emergência: {{ formatDateTime(cycle.emergence_at) }}</small></article>
        <article class="card summary-box"><span>Estágio temporal</span><strong>{{ cycle.dae ?? '—' }} DAE</strong><small>Calculado pela emergência</small></article>
      </section>
      <section class="grid grid-3 operation-grid">
        <button class="operation card" type="button" @click="router.push({ path: '/app/scouting/new', query: { cycleId: cycle.id } })"><Microscope :size="23" /><strong>Novo scouting</strong><span>Registre observações e métricas.</span></button>
        <button class="operation card" type="button" @click="router.push({ path: '/app/auditor', query: { cycleId: cycle.id } })"><ClipboardCheck :size="23" /><strong>Auditar intervenção</strong><span>Execute os checks do motor V2.</span></button>
        <button class="operation card" type="button" @click="router.push({ path: '/app/stewardship', query: { cycleId: cycle.id } })"><ShieldCheck :size="23" /><strong>Stewardship</strong><span>{{ plans.length ? `${plans.length} plano cadastrado` : 'Planejamento pendente' }}</span></button>
      </section>
      <section class="card">
        <div class="card-header"><div><h2 class="card-title">Histórico de scouting</h2><p class="card-subtitle">Sessões deste ciclo</p></div></div>
        <div class="card-body session-list">
          <button v-for="session in sessions" :key="session.id" type="button" @click="router.push(`/app/scouting/sessions/${session.id}`)"><div><strong>{{ formatDateTime(session.started_at) }}</strong><span>{{ session.observation_count }} observações · {{ session.detected_count }} detecções</span></div><StatusBadge :status="session.status" /></button>
          <p v-if="!sessions.length" class="empty-copy">Nenhuma sessão registrada.</p>
        </div>
      </section>
    </template>
  </div>
</template>

<style scoped>
.back-link { display: inline-flex; align-items: center; gap: 6px; margin-bottom: 13px; padding: 0; cursor: pointer; color: var(--ink-500); background: transparent; font-size: .78rem; }
.summary-grid, .operation-grid { margin-bottom: 18px; }
.summary-box { display: grid; min-height: 130px; align-content: start; gap: 7px; padding: 20px; }
.summary-box span { color: var(--ink-500); font-size: .72rem; }
.summary-box strong { font-size: .9rem; line-height: 1.4; }
.summary-box small { color: var(--green-700); font-size: .7rem; font-weight: 720; }
.operation { display: grid; min-height: 145px; justify-items: start; gap: 8px; padding: 20px; cursor: pointer; color: var(--green-700); text-align: left; transition: 150ms ease; }
.operation:hover { transform: translateY(-2px); border-color: var(--green-300); box-shadow: var(--shadow-md); }
.operation strong { color: var(--ink-900); }
.operation span { color: var(--ink-500); font-size: .76rem; }
.session-list { display: grid; gap: 9px; }
.session-list button { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 13px; border: 1px solid var(--line); border-radius: 12px; cursor: pointer; background: var(--surface-muted); text-align: left; }
.session-list button > div { display: grid; gap: 4px; }
.session-list span, .empty-copy { color: var(--ink-500); font-size: .75rem; }
</style>
