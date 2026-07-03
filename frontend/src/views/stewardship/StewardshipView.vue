<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue';
import { Calculator, MapPinned, Plus, ShieldCheck } from '@lucide/vue';
import { useRoute } from 'vue-router';

import EmptyState from '@/components/common/EmptyState.vue';
import ModalDialog from '@/components/common/ModalDialog.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import FieldBoundaryEditor from '@/components/fields/FieldBoundaryEditor.vue';
import FieldBoundaryPreview from '@/components/fields/FieldBoundaryPreview.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import { useUiStore } from '@/stores/ui';
import type { CropCycleResponse, FieldResponse, GeoJsonGeometry, StewardshipPlan, StewardshipProgram } from '@/types/domain';
import { formatArea } from '@/utils/format';
import { localizedText } from '@/utils/i18n';

const route = useRoute();
const catalog = useCatalogStore();
const ui = useUiStore();
const fields = ref<FieldResponse[]>([]);
const cycles = ref<CropCycleResponse[]>([]);
const selectedCycleId = ref(typeof route.query.cycleId === 'string' ? route.query.cycleId : '');
const programs = ref<StewardshipProgram[]>([]);
const plans = ref<StewardshipPlan[]>([]);
const isLoading = ref(false);
const showRefugeModal = ref(false);
const refugeGeometry = ref<GeoJsonGeometry | null>(null);
const refugeArea = ref<number | null>(null);

const selectedCycle = computed(() => cycles.value.find((item) => item.id === selectedCycleId.value));
const selectedField = computed(() => fields.value.find((item) => item.id === selectedCycle.value?.field_id));
const activePlan = computed(() => plans.value[0]);

watch(selectedCycleId, async () => { await loadContext(); });

onMounted(async () => {
  [cycles.value, fields.value] = await Promise.all([api.listCropCycles(), api.listFields()]);
  await catalog.load(cycles.value[0]?.crop_id);
  if (!selectedCycleId.value) selectedCycleId.value = cycles.value.find((item) => item.technology_stack_id)?.id ?? cycles.value[0]?.id ?? '';
  await loadContext();
});

async function loadContext(): Promise<void> {
  const cycle = selectedCycle.value;
  if (!cycle) return;
  isLoading.value = true;
  try {
    [plans.value, programs.value] = await Promise.all([
      api.listStewardshipPlans(cycle.id),
      cycle.technology_stack_id ? api.listStewardshipPrograms(cycle.technology_stack_id) : Promise.resolve([]),
    ]);
  } finally { isLoading.value = false; }
}

async function createPlan(): Promise<void> {
  const cycle = selectedCycle.value;
  const program = programs.value[0];
  if (!cycle?.technology_stack_id || !program) {
    ui.notify({ tone: 'warning', title: 'Programa indisponível', description: 'O ciclo precisa de um technology stack com programa publicado.' }); return;
  }
  const plan = await api.createStewardshipPlan(cycle.id, {
    technology_stack_id: cycle.technology_stack_id,
    stewardship_program_revision_id: program.stewardship_program_revision_id,
    summary: { source: 'part5b' },
  });
  plans.value = [plan];
  ui.notify({ tone: 'success', title: 'Plano criado', description: 'Agora cadastre a área de refúgio.' });
}

async function addRefuge(): Promise<void> {
  const plan = activePlan.value;
  if (!plan || !refugeGeometry.value) return;
  const updated = await api.addRefugeArea(plan.stewardship_plan_id, {
    refuge_type: 'ADJACENT',
    declared_area_ha: refugeArea.value,
    geometry: { geometry: refugeGeometry.value, source: 'DRAWN', source_metadata: { frontend: 'part5b' } },
    notes_i18n: { 'pt-BR': 'Área desenhada no frontend da Parte 5B.' },
  });
  plans.value = [updated];
  showRefugeModal.value = false;
  ui.notify({ tone: 'success', title: 'Refúgio cadastrado', description: 'As métricas espaciais foram atualizadas no modo demonstração.' });
}

async function refresh(): Promise<void> {
  const plan = activePlan.value;
  if (!plan) return;
  const updated = await api.refreshStewardshipMetrics(plan.stewardship_plan_id);
  plans.value = [updated];
  ui.notify({ tone: 'info', title: 'Métricas recalculadas', description: 'Percentual e distância foram atualizados.' });
}
</script>

<template>
  <div class="app-page">
    <header class="page-header">
      <div><span class="page-kicker"><ShieldCheck :size="15" /> Manejo de resistência</span><h1 class="page-title">Stewardship e refúgio</h1><p class="page-description">Planeje a área convencional associada ao ciclo biotecnológico e acompanhe conformidade espacial.</p></div>
      <div class="page-actions"><button v-if="activePlan" class="button button-secondary" type="button" @click="refresh"><Calculator :size="17" /> Recalcular métricas</button><button v-if="activePlan" class="button button-primary" type="button" @click="showRefugeModal = true"><Plus :size="17" /> Área de refúgio</button></div>
    </header>

    <section class="card cycle-selector"><div class="card-body form-grid"><label class="field-group form-span-2"><span class="field-label">Ciclo agrícola</span><select v-model="selectedCycleId" class="select"><option v-for="cycle in cycles" :key="cycle.id" :value="cycle.id">{{ fields.find((field) => field.id === cycle.field_id)?.name }} · {{ cycle.season_code }}</option></select></label></div></section>

    <section class="stewardship-grid">
      <div class="card field-panel">
        <FieldBoundaryPreview :geometry="selectedField?.boundary_geojson" :height="340" label="Área do ciclo Bt" />
        <div class="field-caption"><div><span>Talhão</span><strong>{{ selectedField?.name ?? '—' }}</strong></div><div><span>Área</span><strong>{{ formatArea(selectedField?.calculated_area_ha) }}</strong></div><div><span>Stack</span><strong>{{ catalog.stackName(selectedCycle?.technology_stack_id) }}</strong></div></div>
      </div>

      <div class="card plan-panel">
        <div class="card-header"><div><h2 class="card-title">Situação do plano</h2><p class="card-subtitle">Programa e métricas calculadas</p></div><StatusBadge :status="activePlan?.status ?? 'PENDING'" /></div>
        <div v-if="activePlan" class="card-body plan-metrics">
          <div><span>Área de refúgio</span><strong>{{ activePlan.refuge_percentage ?? '—' }}%</strong></div>
          <div><span>Distância mínima</span><strong>{{ activePlan.minimum_distance_m ?? '—' }} m</strong></div>
          <div><span>Status espacial</span><strong>{{ activePlan.spatial_status ?? 'PENDING' }}</strong></div>
          <div><span>Programa</span><strong>{{ localizedText(programs[0]?.names_i18n, 'pt-BR', programs[0]?.code ?? 'Não identificado') }}</strong></div>
        </div>
        <EmptyState v-else-if="!isLoading" title="Plano não cadastrado" description="Crie o plano obrigatório e depois desenhe a área de refúgio." action-label="Criar plano" @action="createPlan" />
      </div>
    </section>

    <section class="card program-card">
      <div class="card-header"><div><h2 class="card-title">Programa associado ao stack</h2><p class="card-subtitle">Regras publicadas e versão aplicável</p></div></div>
      <div class="card-body">
        <EmptyState v-if="!programs.length" title="Nenhum programa publicado" description="O stack selecionado não possui programa de stewardship disponível." />
        <article v-for="program in programs" :key="program.stewardship_program_revision_id" class="program-row"><span class="program-icon"><ShieldCheck :size="20" /></span><div><strong>{{ localizedText(program.names_i18n, 'pt-BR', program.code) }}</strong><p>{{ localizedText(program.descriptions_i18n, 'pt-BR', 'Sem descrição.') }}</p></div><StatusBadge :status="program.is_mandatory ? 'MANDATORY' : 'OPTIONAL'" /></article>
      </div>
    </section>

    <ModalDialog :open="showRefugeModal" title="Cadastrar área de refúgio" description="Desenhe o polígono da área convencional vinculada ao plano." width="820px" @close="showRefugeModal = false">
      <div class="field-group"><span class="field-label">Área declarada (ha)</span><input v-model.number="refugeArea" class="input" type="number" min="0" step="0.01" /></div>
      <div class="modal-editor"><FieldBoundaryEditor v-model="refugeGeometry" /></div>
      <template #footer><button class="button button-ghost" type="button" @click="showRefugeModal = false">Cancelar</button><button class="button button-primary" type="button" :disabled="!refugeGeometry" @click="addRefuge"><MapPinned :size="17" /> Salvar área</button></template>
    </ModalDialog>
  </div>
</template>

<style scoped>
.cycle-selector { margin-bottom: 18px; }
.stewardship-grid { display: grid; grid-template-columns: minmax(0, 1.25fr) minmax(320px, .75fr); gap: 18px; margin-bottom: 18px; }
.field-panel { overflow: hidden; padding: 12px; }
.field-caption { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; padding: 14px 5px 3px; }
.field-caption div, .plan-metrics div { display: grid; gap: 4px; }
.field-caption span, .plan-metrics span { color: var(--ink-500); font-size: .68rem; }
.field-caption strong, .plan-metrics strong { font-size: .76rem; line-height: 1.4; }
.plan-panel { overflow: hidden; }
.plan-metrics { display: grid; grid-template-columns: 1fr 1fr; gap: 15px; }
.program-card { overflow: hidden; }
.program-row { display: grid; grid-template-columns: auto 1fr auto; align-items: center; gap: 12px; padding: 14px; border: 1px solid var(--line); border-radius: 13px; background: var(--surface-muted); }
.program-icon { display: grid; width: 40px; height: 40px; place-items: center; border-radius: 12px; color: var(--green-800); background: var(--green-100); }
.program-row strong { font-size: .82rem; }
.program-row p { margin: 4px 0 0; color: var(--ink-500); font-size: .72rem; line-height: 1.45; }
.modal-editor { margin-top: 18px; }
@media (max-width: 920px) { .stewardship-grid { grid-template-columns: 1fr; } }
@media (max-width: 620px) { .field-caption, .plan-metrics { grid-template-columns: 1fr; } }
</style>
