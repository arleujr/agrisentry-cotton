<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import {
  AlertTriangle,
  ClipboardCheck,
  MapPinned,
  Microscope,
  Plus,
  ShieldAlert,
  Sprout,
  TrendingUp,
} from '@lucide/vue';
import { useRouter } from 'vue-router';

import AlertList from '@/components/dashboard/AlertList.vue';
import ActionTile from '@/components/dashboard/ActionTile.vue';
import FieldCard from '@/components/fields/FieldCard.vue';
import LoadingPanel from '@/components/common/LoadingPanel.vue';
import MetricCard from '@/components/common/MetricCard.vue';
import PhenologyTimeline from '@/components/phenology/PhenologyTimeline.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import type { CropCycleResponse, DashboardAlert, FieldResponse, ScoutingSessionResponse, StageGuideStage } from '@/types/domain';
import { compactNumber, formatArea } from '@/utils/format';

const router = useRouter();
const catalog = useCatalogStore();
const fields = ref<FieldResponse[]>([]);
const cycles = ref<CropCycleResponse[]>([]);
const sessions = ref<ScoutingSessionResponse[]>([]);
const stages = ref<StageGuideStage[]>([]);
const isLoading = ref(true);

const activeCycle = computed(() => cycles.value.find((cycle) => cycle.status === 'ACTIVE') ?? cycles.value[0]);
const totalArea = computed(() => fields.value.reduce((sum, field) => sum + (field.calculated_area_ha ?? field.declared_area_ha ?? 0), 0));
const detectedCount = computed(() => sessions.value.reduce((sum, session) => sum + session.detected_count, 0));
const alertCount = computed(() => alerts.value.filter((alert) => alert.severity !== 'success').length);

const alerts = computed<DashboardAlert[]>(() => {
  const result: DashboardAlert[] = [];
  const active = activeCycle.value;
  if (active?.technology_stack_id) {
    result.push({
      id: 'refuge',
      severity: 'critical',
      title: 'Plano de refúgio exige atenção',
      description: 'O stack biotecnológico ativo possui um plano demonstrativo ainda não conforme.',
      actionLabel: 'Revisar stewardship',
      to: '/app/stewardship',
    });
  }
  if (detectedCount.value > 0) {
    result.push({
      id: 'scouting',
      severity: 'warning',
      title: `${detectedCount.value} alvo detectado no scouting recente`,
      description: 'Revise a observação, o estádio e o histórico antes de submeter uma avaliação.',
      actionLabel: 'Abrir scouting',
      to: '/app/scouting',
    });
  }
  if (active?.cultivar_verification === 'VERIFIED' && active.stack_verification === 'VERIFIED') {
    result.push({
      id: 'genetics',
      severity: 'success',
      title: 'Genética verificada no ciclo ativo',
      description: 'Cultivar e technology stack estão disponíveis para os checks do Auditor.',
      to: `/app/crop-cycles/${active.id}`,
    });
  }
  return result;
});

async function load(): Promise<void> {
  isLoading.value = true;
  try {
    fields.value = await api.listFields();
    cycles.value = await api.listCropCycles();
    const sessionLists = await Promise.all(cycles.value.map((cycle) => api.listScoutingSessions(cycle.id)));
    sessions.value = sessionLists.flat();
    stages.value = await api.getStageGuide(cycles.value[0]?.crop_id);
    await catalog.load(cycles.value[0]?.crop_id);
  } finally {
    isLoading.value = false;
  }
}

onMounted(load);
</script>

<template>
  <div class="app-page dashboard-page">
    <header class="page-header dashboard-header">
      <div>
        <span class="page-kicker"><TrendingUp :size="15" /> Operação em tempo real</span>
        <h1 class="page-title">Bom dia. O campo pede atenção em três pontos.</h1>
        <p class="page-description">
          Acompanhe talhões, scouting, genética e stewardship antes de transformar uma observação em operação.
        </p>
      </div>
      <div class="page-actions">
        <button class="button button-secondary" type="button" @click="router.push('/app/scouting/new')">
          <Microscope :size="18" /> Novo scouting
        </button>
        <button class="button button-primary" type="button" @click="router.push('/app/auditor')">
          <ClipboardCheck :size="18" /> Abrir Auditor
        </button>
      </div>
    </header>

    <LoadingPanel v-if="isLoading" :rows="4" class="card" />
    <template v-else>
      <section class="grid grid-4 metrics-grid">
        <MetricCard label="Talhões ativos" :value="fields.length" description="2 áreas no tenant demo" :icon="MapPinned" />
        <MetricCard label="Área monitorada" :value="formatArea(totalArea)" description="Área calculada e declarada" :icon="Sprout" tone="blue" />
        <MetricCard label="Detecções recentes" :value="compactNumber(detectedCount)" description="Últimas sessões de scouting" :icon="Microscope" tone="amber" />
        <MetricCard label="Alertas operacionais" :value="alertCount" description="Genética, refúgio e monitoramento" :icon="AlertTriangle" tone="neutral" />
      </section>

      <section class="grid grid-3 action-grid">
        <ActionTile title="Cadastrar talhão" description="Crie a área permanente, desenhe o polígono e vincule a safra." :icon="Plus" to="/app/fields/new" />
        <ActionTile title="Registrar scouting" description="Abra uma sessão, identifique o alvo e informe a métrica de monitoramento." :icon="Microscope" to="/app/scouting/new" tone="blue" />
        <ActionTile title="Auditar intervenção" description="Cruze alvo, genética, modalidade, estágio, clima, histórico e stewardship." :icon="ClipboardCheck" to="/app/auditor" tone="sand" />
      </section>

      <section class="dashboard-main-grid">
        <div class="card alerts-card">
          <div class="card-header">
            <div>
              <h2 class="card-title">Prioridades do dia</h2>
              <p class="card-subtitle">Alertas derivados do estado operacional do tenant.</p>
            </div>
            <ShieldAlert :size="21" class="header-icon" />
          </div>
          <div class="card-body"><AlertList :alerts="alerts" /></div>
        </div>
        <div class="card cycle-card">
          <div class="cycle-cover">
            <span>Ciclo ativo</span>
            <strong>{{ activeCycle?.season_code ?? 'Sem safra ativa' }}</strong>
            <small>{{ activeCycle?.dae ?? '—' }} DAE</small>
          </div>
          <div class="cycle-info">
            <div><span>Cultivar</span><strong>{{ catalog.cultivarName(activeCycle?.cultivar_id) }}</strong></div>
            <div><span>Tecnologia</span><strong>{{ catalog.stackName(activeCycle?.technology_stack_id) }}</strong></div>
            <button class="button button-secondary" type="button" @click="activeCycle && router.push(`/app/crop-cycles/${activeCycle.id}`)">Abrir ciclo</button>
          </div>
        </div>
      </section>

      <PhenologyTimeline :stages="stages" :current-dae="activeCycle?.dae" compact />

      <section class="fields-section">
        <div class="section-heading">
          <div>
            <span class="page-kicker">Mapa operacional</span>
            <h2>Talhões do tenant</h2>
          </div>
          <button class="button button-ghost" type="button" @click="router.push('/app/fields')">Ver todos</button>
        </div>
        <div class="grid grid-2">
          <FieldCard v-for="field in fields.slice(0, 2)" :key="field.id" :field="field" />
        </div>
      </section>
    </template>
  </div>
</template>

<style scoped>
.dashboard-page { display: grid; gap: 22px; }
.dashboard-header { margin-bottom: 0; }
.metrics-grid { gap: 14px; }
.action-grid { gap: 14px; }
.dashboard-main-grid { display: grid; grid-template-columns: minmax(0, 1.45fr) minmax(300px, .55fr); gap: 18px; }
.header-icon { color: var(--green-600); }
.cycle-card { overflow: hidden; }
.cycle-cover { display: grid; min-height: 155px; align-content: end; gap: 4px; padding: 22px; color: #fff; background: radial-gradient(circle at 80% 20%, rgb(255 255 255 / 18%), transparent 10rem), linear-gradient(145deg, #164a3b, #2e7a61); }
.cycle-cover span { color: #aed4c5; font-size: .7rem; font-weight: 850; letter-spacing: .12em; text-transform: uppercase; }
.cycle-cover strong { font-size: 1.5rem; }
.cycle-cover small { color: #d1e7df; }
.cycle-info { display: grid; gap: 13px; padding: 18px; }
.cycle-info div { display: grid; gap: 3px; }
.cycle-info span { color: var(--ink-500); font-size: .7rem; }
.cycle-info strong { font-size: .84rem; line-height: 1.4; }
.fields-section { display: grid; gap: 14px; }
.section-heading { display: flex; align-items: flex-end; justify-content: space-between; gap: 18px; }
.section-heading h2 { margin-bottom: 0; font-size: 1.35rem; }
@media (max-width: 1050px) { .dashboard-main-grid { grid-template-columns: 1fr; } }
@media (max-width: 760px) { .dashboard-page { gap: 16px; } }
</style>
