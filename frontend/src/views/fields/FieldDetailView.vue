<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { ArrowLeft, CalendarPlus, MapPinned, Microscope, Pencil, ShieldCheck } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import EmptyState from '@/components/common/EmptyState.vue';
import LoadingPanel from '@/components/common/LoadingPanel.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import FieldBoundaryPreview from '@/components/fields/FieldBoundaryPreview.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import type { CropCycleResponse, FieldResponse, ScoutingSessionResponse } from '@/types/domain';
import { formatArea, formatDate } from '@/utils/format';

const route = useRoute();
const router = useRouter();
const catalog = useCatalogStore();
const field = ref<FieldResponse | null>(null);
const cycles = ref<CropCycleResponse[]>([]);
const sessions = ref<ScoutingSessionResponse[]>([]);
const isLoading = ref(true);

const fieldId = computed(() => String(route.params.fieldId));
const currentCycle = computed(() => cycles.value.find((cycle) => cycle.id === field.value?.current_crop_cycle_id) ?? cycles.value[0]);

onMounted(async () => {
  try {
    field.value = await api.getField(fieldId.value);
    cycles.value = await api.listCropCycles(fieldId.value);
    await catalog.load(cycles.value[0]?.crop_id);
    if (currentCycle.value) sessions.value = await api.listScoutingSessions(currentCycle.value.id);
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <div class="app-page">
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <template v-else-if="field">
      <header class="page-header">
        <div>
          <button class="back-link" type="button" @click="router.push('/app/fields')"><ArrowLeft :size="16" /> Talhões</button>
          <span class="page-kicker"><MapPinned :size="15" /> {{ field.external_code ?? 'Sem código' }}</span>
          <h1 class="page-title">{{ field.name }}</h1>
          <p class="page-description">{{ field.description_i18n?.['pt-BR'] ?? 'Painel operacional e histórico de safras do talhão.' }}</p>
        </div>
        <div class="page-actions">
          <button class="button button-secondary" type="button"><Pencil :size="17" /> Editar cadastro</button>
          <button class="button button-primary" type="button" @click="router.push({ path: '/app/crop-cycles/new', query: { fieldId: field.id } })">
            <CalendarPlus :size="17" /> Novo ciclo
          </button>
        </div>
      </header>

      <section class="detail-grid">
        <div class="card map-card">
          <FieldBoundaryPreview :geometry="field.boundary_geojson" :height="330" :label="field.name" />
        </div>
        <div class="card summary-card">
          <div class="card-header">
            <div><h2 class="card-title">Resumo territorial</h2><p class="card-subtitle">Cadastro permanente</p></div>
            <StatusBadge :status="field.registration_status" />
          </div>
          <div class="card-body summary-list">
            <div><span>Área calculada</span><strong>{{ formatArea(field.calculated_area_ha) }}</strong></div>
            <div><span>Área declarada</span><strong>{{ formatArea(field.declared_area_ha) }}</strong></div>
            <div><span>Jurisdição</span><strong>{{ field.jurisdiction_code }}</strong></div>
            <div><span>Fuso horário</span><strong>{{ field.timezone }}</strong></div>
            <div><span>Safra atual</span><strong>{{ field.current_season_code ?? 'Sem safra' }}</strong></div>
          </div>
        </div>
      </section>

      <section class="card cycle-panel">
        <div class="card-header">
          <div><h2 class="card-title">Ciclo agrícola atual</h2><p class="card-subtitle">Genética, estádio e situação operacional</p></div>
          <StatusBadge :status="currentCycle?.status" />
        </div>
        <div v-if="currentCycle" class="card-body cycle-grid">
          <div><span>Safra</span><strong>{{ currentCycle.season_code }}</strong></div>
          <div><span>Cultivar</span><strong>{{ catalog.cultivarName(currentCycle.cultivar_id) }}</strong></div>
          <div><span>Technology stack</span><strong>{{ catalog.stackName(currentCycle.technology_stack_id) }}</strong></div>
          <div><span>Plantio</span><strong>{{ formatDate(currentCycle.planting_date) }}</strong></div>
          <div><span>DAE</span><strong>{{ currentCycle.dae ?? '—' }}</strong></div>
          <div><span>Verificação genética</span><strong>{{ currentCycle.cultivar_verification }}</strong></div>
        </div>
        <EmptyState v-else title="Sem ciclo agrícola" description="Crie uma safra para ativar scouting e auditoria." action-label="Criar ciclo" @action="router.push({ path: '/app/crop-cycles/new', query: { fieldId: field.id } })" />
      </section>

      <section class="grid grid-3 operation-actions">
        <button class="operation-card card" type="button" @click="router.push({ path: '/app/scouting/new', query: { cycleId: currentCycle?.id } })">
          <Microscope :size="22" /><strong>Iniciar scouting</strong><span>Abra uma sessão e registre alvos e métricas.</span>
        </button>
        <button class="operation-card card" type="button" @click="router.push({ path: '/app/auditor', query: { cycleId: currentCycle?.id } })">
          <ShieldCheck :size="22" /><strong>Auditar intervenção</strong><span>Cruze genética, modalidade, histórico e clima.</span>
        </button>
        <button class="operation-card card" type="button" @click="router.push({ path: '/app/stewardship', query: { cycleId: currentCycle?.id } })">
          <MapPinned :size="22" /><strong>Planejar refúgio</strong><span>Cadastre a área e recalcule métricas espaciais.</span>
        </button>
      </section>

      <section class="card">
        <div class="card-header"><div><h2 class="card-title">Scouting recente</h2><p class="card-subtitle">Sessões vinculadas ao ciclo atual</p></div></div>
        <div class="card-body">
          <EmptyState v-if="!sessions.length" title="Sem sessões de scouting" description="Inicie o primeiro monitoramento deste ciclo." />
          <div v-else class="session-list">
            <button v-for="session in sessions" :key="session.id" type="button" @click="router.push(`/app/scouting/sessions/${session.id}`)">
              <div><strong>{{ formatDate(session.started_at) }}</strong><span>{{ session.observation_count }} observações · {{ session.detected_count }} detecções</span></div>
              <StatusBadge :status="session.status" />
            </button>
          </div>
        </div>
      </section>
    </template>
  </div>
</template>

<style scoped>
.back-link { display: inline-flex; align-items: center; gap: 6px; margin-bottom: 13px; padding: 0; cursor: pointer; color: var(--ink-500); background: transparent; font-size: .78rem; }
.detail-grid { display: grid; grid-template-columns: minmax(0, 1.5fr) minmax(300px, .5fr); gap: 18px; margin-bottom: 18px; }
.map-card { padding: 12px; }
.summary-list { display: grid; gap: 14px; }
.summary-list div, .cycle-grid div { display: grid; gap: 4px; }
.summary-list span, .cycle-grid span { color: var(--ink-500); font-size: .72rem; }
.summary-list strong, .cycle-grid strong { font-size: .84rem; }
.cycle-panel { margin-bottom: 18px; }
.cycle-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 18px; }
.operation-actions { margin-bottom: 18px; }
.operation-card { display: grid; min-height: 150px; justify-items: start; gap: 8px; padding: 20px; cursor: pointer; color: var(--green-800); text-align: left; transition: 160ms ease; }
.operation-card:hover { transform: translateY(-2px); border-color: var(--green-300); box-shadow: var(--shadow-md); }
.operation-card strong { color: var(--ink-900); }
.operation-card span { color: var(--ink-500); font-size: .78rem; line-height: 1.5; }
.session-list { display: grid; gap: 9px; }
.session-list button { display: flex; align-items: center; justify-content: space-between; gap: 15px; padding: 13px; border: 1px solid var(--line); border-radius: 12px; cursor: pointer; background: var(--surface-muted); text-align: left; }
.session-list button > div { display: grid; gap: 4px; }
.session-list span { color: var(--ink-500); font-size: .74rem; }
@media (max-width: 900px) { .detail-grid { grid-template-columns: 1fr; } }
@media (max-width: 680px) { .cycle-grid { grid-template-columns: 1fr 1fr; } }
</style>
