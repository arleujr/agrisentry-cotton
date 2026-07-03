<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue';
import {
  Activity,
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

import ActionTile from '@/components/dashboard/ActionTile.vue';
import AlertList from '@/components/dashboard/AlertList.vue';
import FieldDecisionCenter from '@/components/dashboard/FieldDecisionCenter.vue';
import FieldOperationsMap from '@/components/dashboard/FieldOperationsMap.vue';
import ScoutingPulse from '@/components/dashboard/ScoutingPulse.vue';
import LoadingPanel from '@/components/common/LoadingPanel.vue';
import MetricCard from '@/components/common/MetricCard.vue';
import PhenologyTimeline from '@/components/phenology/PhenologyTimeline.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import { useOperationalContextStore } from '@/stores/operational-context';
import type {
  CropCycleResponse,
  DashboardAlert,
  ScoutingObservationResponse,
  ScoutingSessionResponse,
  StageGuideStage,
  UUID,
} from '@/types/domain';
import { compactNumber, formatArea } from '@/utils/format';
import { localizedText } from '@/utils/i18n';

const router = useRouter();
const catalog = useCatalogStore();
const operationalContext = useOperationalContextStore();
const sessions = ref<ScoutingSessionResponse[]>([]);
const observations = ref<ScoutingObservationResponse[]>([]);
const stages = ref<StageGuideStage[]>([]);
const isLoading = ref(true);
const isRefreshingCycle = ref(false);
let requestVersion = 0;

const fields = computed(() => operationalContext.fields);
const activeCycle = computed<CropCycleResponse | null>(
  () =>
    operationalContext.selectedCropCycle ??
    operationalContext.cropCycles.find((cycle) => cycle.status === 'ACTIVE') ??
    operationalContext.cropCycles[0] ??
    null,
);
const selectedField = computed(() => operationalContext.selectedField);
const totalArea = computed(() =>
  fields.value.reduce(
    (sum, field) => sum + (field.calculated_area_ha ?? field.declared_area_ha ?? 0),
    0,
  ),
);
const detectedCount = computed(() =>
  sessions.value.reduce((sum, session) => sum + session.detected_count, 0),
);
const targetNames = computed<Record<UUID, string>>(() =>
  Object.fromEntries(
    catalog.targets.map((target) => [target.id, catalog.targetName(target.id)]),
  ),
);
const alertCount = computed(
  () => alerts.value.filter((alert) => alert.severity !== 'success').length,
);

const currentStage = computed(() => {
  const dae = activeCycle.value?.dae;
  if (dae === null || dae === undefined) return null;

  return (
    stages.value.find((stage) => {
      const afterStart = stage.dae_start === null || stage.dae_start === undefined || dae >= stage.dae_start;
      const beforeEnd = stage.dae_end === null || stage.dae_end === undefined || dae <= stage.dae_end;
      return afterStart && beforeEnd;
    }) ?? null
  );
});

const currentStageName = computed(() =>
  localizedText(currentStage.value?.names_i18n, 'pt-BR', 'Estádio não definido'),
);

function navigateDecision(destination: 'cycle' | 'phenology' | 'scouting' | 'auditor' | 'stewardship'): void {
  const destinations = {
    cycle: activeCycle.value ? `/app/crop-cycles/${activeCycle.value.id}` : '/app/crop-cycles',
    phenology: '/app/education/stages',
    scouting: sessions.value.length ? '/app/scouting' : '/app/scouting/new',
    auditor: '/app/auditor',
    stewardship: '/app/stewardship',
  };

  void router.push(destinations[destination]);
}

const alerts = computed<DashboardAlert[]>(() => {
  const result: DashboardAlert[] = [];
  const cycle = activeCycle.value;

  if (!cycle) {
    return [
      {
        id: 'cycle-missing',
        severity: 'info',
        title: 'Selecione ou crie um ciclo agrícola',
        description: 'O contexto operacional precisa de um ciclo para ativar scouting, fenologia e auditoria.',
        actionLabel: 'Criar ciclo',
        to: '/app/crop-cycles/new',
      },
    ];
  }

  if (cycle.technology_stack_id) {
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

  if (
    cycle.cultivar_verification === 'VERIFIED' &&
    cycle.stack_verification === 'VERIFIED'
  ) {
    result.push({
      id: 'genetics',
      severity: 'success',
      title: 'Genética verificada no ciclo selecionado',
      description: 'Cultivar e technology stack estão disponíveis para os checks do Auditor.',
      to: `/app/crop-cycles/${cycle.id}`,
    });
  }

  if (!result.length) {
    result.push({
      id: 'clear',
      severity: 'success',
      title: 'Nenhuma prioridade crítica neste contexto',
      description: 'Continue acompanhando scouting, fenologia e histórico operacional.',
      to: '/app/scouting',
    });
  }

  return result;
});

async function loadCycleData(): Promise<void> {
  const cycle = activeCycle.value;
  const currentVersion = ++requestVersion;
  isRefreshingCycle.value = true;

  try {
    sessions.value = [];
    observations.value = [];
    stages.value = [];

    if (!cycle) return;

    const [sessionData, stageData] = await Promise.all([
      api.listScoutingSessions(cycle.id),
      api.getStageGuide(cycle.crop_id),
      catalog.load(cycle.crop_id),
    ]);
    const observationResults = await Promise.allSettled(
      sessionData.map((session) => api.listObservations(session.id)),
    );

    if (currentVersion !== requestVersion) return;
    sessions.value = sessionData;
    observations.value = observationResults.flatMap((result) =>
      result.status === 'fulfilled' ? result.value : [],
    );
    stages.value = stageData;
  } finally {
    if (currentVersion === requestVersion) isRefreshingCycle.value = false;
  }
}

async function load(): Promise<void> {
  isLoading.value = true;
  try {
    await operationalContext.load();
    await loadCycleData();
  } finally {
    isLoading.value = false;
  }
}

function selectField(fieldId: UUID): void {
  operationalContext.selectField(fieldId);
}

watch(
  () => operationalContext.selectedCropCycleId,
  (cycleId, previousCycleId) => {
    if (!operationalContext.loaded || isLoading.value || cycleId === previousCycleId) return;
    void loadCycleData();
  },
);

onMounted(load);
</script>

<template>
  <div class="app-page dashboard-page">
    <header class="page-header dashboard-header">
      <div>
        <span class="page-kicker"><TrendingUp :size="15" /> Central operacional</span>
        <h1 class="page-title">Visão operacional da fazenda</h1>
        <p class="page-description">
          Mapa, prioridades, ciclo e fenologia reunidos para orientar a próxima decisão de campo.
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

    <LoadingPanel v-if="isLoading" :rows="5" class="card" />

    <template v-else>
      <section class="dashboard-command-grid">
        <FieldOperationsMap
          :fields="fields"
          :observations="observations"
          :target-names="targetNames"
          :selected-field-id="selectedField?.id"
          :detected-count="detectedCount"
          @select="selectField"
          @open="router.push(`/app/fields/${$event}`)"
        />

        <aside class="dashboard-command-rail">
          <section class="card priorities-card">
            <div class="card-header">
              <div>
                <span class="rail-eyebrow">Agora</span>
                <h2 class="card-title">Prioridades do contexto</h2>
                <p class="card-subtitle">Alertas do talhão e ciclo selecionados.</p>
              </div>
              <ShieldAlert :size="21" class="header-icon" />
            </div>
            <div class="card-body">
              <AlertList :alerts="alerts" />
            </div>
          </section>

          <section class="card cycle-brief" :class="{ refreshing: isRefreshingCycle }">
            <div class="cycle-brief-cover">
              <div>
                <span>Ciclo selecionado</span>
                <strong>{{ activeCycle?.season_code ?? 'Sem ciclo agrícola' }}</strong>
              </div>
              <b>{{ activeCycle?.dae ?? '—' }} <small>DAE</small></b>
            </div>
            <div class="cycle-brief-body">
              <div>
                <span>Talhão</span>
                <strong>{{ selectedField?.name ?? 'Não selecionado' }}</strong>
              </div>
              <div>
                <span>Cultivar</span>
                <strong>{{ catalog.cultivarName(activeCycle?.cultivar_id) }}</strong>
              </div>
              <div>
                <span>Tecnologia</span>
                <strong>{{ catalog.stackName(activeCycle?.technology_stack_id) }}</strong>
              </div>
              <button
                class="button button-secondary"
                type="button"
                :disabled="!activeCycle"
                @click="activeCycle && router.push(`/app/crop-cycles/${activeCycle.id}`)"
              >
                Abrir ciclo agrícola
              </button>
            </div>
          </section>

          <ScoutingPulse
            :sessions="sessions"
            :observations="observations"
            :target-names="targetNames"
            @open="router.push(`/app/scouting/sessions/${$event}`)"
          />
        </aside>
      </section>

      <section class="grid grid-4 metrics-grid">
        <MetricCard
          label="Talhões monitorados"
          :value="fields.length"
          description="Áreas disponíveis no mapa"
          :icon="MapPinned"
        />
        <MetricCard
          label="Área da fazenda"
          :value="formatArea(totalArea)"
          description="Soma das áreas calculadas"
          :icon="Sprout"
          tone="blue"
        />
        <MetricCard
          label="Detecções no ciclo"
          :value="compactNumber(detectedCount)"
          description="Sessões de scouting selecionadas"
          :icon="Microscope"
          tone="amber"
        />
        <MetricCard
          label="Prioridades abertas"
          :value="alertCount"
          description="Itens que pedem ação"
          :icon="AlertTriangle"
          tone="neutral"
        />
      </section>

      <FieldDecisionCenter
        :context-ready="Boolean(selectedField && activeCycle)"
        :season-code="activeCycle?.season_code"
        :dae="activeCycle?.dae"
        :stage-name="currentStageName"
        :observation-count="observations.length"
        :detected-count="detectedCount"
        :has-technology-stack="Boolean(activeCycle?.technology_stack_id)"
        @navigate="navigateDecision"
      />

      <PhenologyTimeline
        v-if="stages.length"
        :stages="stages"
        :current-dae="activeCycle?.dae"
        compact
      />

      <section class="grid grid-3 action-grid" aria-label="Ações operacionais rápidas">
        <ActionTile
          title="Cadastrar talhão"
          description="Crie a área permanente, desenhe o polígono e vincule a safra."
          :icon="Plus"
          to="/app/fields/new"
        />
        <ActionTile
          title="Registrar scouting"
          description="Abra uma sessão, identifique o alvo e informe a métrica de monitoramento."
          :icon="Activity"
          to="/app/scouting/new"
          tone="blue"
        />
        <ActionTile
          title="Auditar intervenção"
          description="Cruze alvo, genética, modalidade, estágio, clima, histórico e stewardship."
          :icon="ClipboardCheck"
          to="/app/auditor"
          tone="sand"
        />
      </section>
    </template>
  </div>
</template>

<style scoped>
.dashboard-page { display: grid; gap: 20px; }
.dashboard-header { margin-bottom: 0; }
.dashboard-command-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.65fr) minmax(320px, .7fr);
  align-items: start;
  gap: 18px;
}
.dashboard-command-rail { display: grid; gap: 18px; }
.priorities-card { overflow: hidden; }
.header-icon { color: var(--green-600); }
.rail-eyebrow { display: block; margin-bottom: 5px; color: var(--green-700); font-size: .65rem; font-weight: 850; letter-spacing: .11em; text-transform: uppercase; }
.cycle-brief { overflow: hidden; transition: opacity 150ms ease; }
.cycle-brief.refreshing { opacity: .65; }
.cycle-brief-cover {
  display: flex;
  min-height: 138px;
  align-items: flex-end;
  justify-content: space-between;
  gap: 18px;
  padding: 20px;
  color: #fff;
  background:
    radial-gradient(circle at 82% 18%, rgb(255 255 255 / 18%), transparent 9rem),
    linear-gradient(145deg, #164a3b, #2e7a61);
}
.cycle-brief-cover div { display: grid; gap: 5px; }
.cycle-brief-cover span { color: #aed4c5; font-size: .65rem; font-weight: 850; letter-spacing: .11em; text-transform: uppercase; }
.cycle-brief-cover strong { font-size: 1.12rem; }
.cycle-brief-cover b { font-size: 2.1rem; letter-spacing: -.06em; }
.cycle-brief-cover small { color: #d1e7df; font-size: .66rem; letter-spacing: .05em; }
.cycle-brief-body { display: grid; gap: 12px; padding: 17px 18px 18px; }
.cycle-brief-body div { display: grid; gap: 3px; }
.cycle-brief-body span { color: var(--ink-500); font-size: .67rem; }
.cycle-brief-body strong { font-size: .79rem; line-height: 1.4; }
.metrics-grid,
.action-grid { gap: 14px; }
@media (max-width: 1220px) {
  .dashboard-command-grid { grid-template-columns: 1fr; }
  .dashboard-command-rail { grid-template-columns: minmax(0, 1fr) minmax(300px, .55fr); }
}
@media (max-width: 800px) {
  .dashboard-command-rail { grid-template-columns: 1fr; }
}
@media (max-width: 760px) {
  .dashboard-page { gap: 16px; }
}
</style>
