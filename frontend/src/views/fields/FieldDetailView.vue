<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import {
  Activity,
  ArrowLeft,
  CalendarDays,
  CalendarPlus,
  Clock3,
  MapPinned,
  Microscope,
  Radar,
  ShieldCheck,
  Sprout,
  TriangleAlert,
} from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import EmptyState from '@/components/common/EmptyState.vue';
import LoadingPanel from '@/components/common/LoadingPanel.vue';
import MetricCard from '@/components/common/MetricCard.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import FieldDecisionCenter from '@/components/dashboard/FieldDecisionCenter.vue';
import FieldBoundaryPreview from '@/components/fields/FieldBoundaryPreview.vue';
import FieldCycleTimeline from '@/components/fields/FieldCycleTimeline.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import { useOperationalContextStore } from '@/stores/operational-context';
import type {
  CropCycleResponse,
  FieldResponse,
  ScoutingSessionResponse,
  StageGuideStage,
  UUID,
} from '@/types/domain';
import { formatArea, formatDate, formatDateTime } from '@/utils/format';
import { localizedText } from '@/utils/i18n';

const route = useRoute();
const router = useRouter();
const catalog = useCatalogStore();
const operationalContext = useOperationalContextStore();

const field = ref<FieldResponse | null>(null);
const cycles = ref<CropCycleResponse[]>([]);
const sessions = ref<ScoutingSessionResponse[]>([]);
const stages = ref<StageGuideStage[]>([]);
const isLoading = ref(true);
const loadError = ref<string | null>(null);

const fieldId = computed(() => String(route.params.fieldId));
const currentCycle = computed<CropCycleResponse | null>(() =>
  cycles.value.find((cycle) => cycle.id === field.value?.current_crop_cycle_id) ??
  cycles.value.find((cycle) => cycle.status === 'ACTIVE') ??
  cycles.value[0] ??
  null,
);
const totalObservations = computed(() =>
  sessions.value.reduce((sum, session) => sum + session.observation_count, 0),
);
const totalDetections = computed(() =>
  sessions.value.reduce((sum, session) => sum + session.detected_count, 0),
);
const latestSessions = computed(() =>
  [...sessions.value]
    .sort(
      (left, right) =>
        new Date(right.started_at).getTime() - new Date(left.started_at).getTime(),
    )
    .slice(0, 4),
);
const currentStage = computed(() => {
  const dae = currentCycle.value?.dae;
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
const fieldArea = computed(() => field.value?.calculated_area_ha ?? field.value?.declared_area_ha ?? null);

function navigateDecision(destination: 'cycle' | 'phenology' | 'scouting' | 'auditor' | 'stewardship'): void {
  const cycle = currentCycle.value;

  if (!cycle && destination !== 'phenology') {
    void router.push({ path: '/app/crop-cycles/new', query: { fieldId: fieldId.value } });
    return;
  }

  const destinations = {
    cycle: `/app/crop-cycles/${cycle?.id}`,
    phenology: '/app/education/stages',
    scouting: sessions.value.length ? '/app/scouting' : `/app/scouting/new?cycleId=${cycle?.id}`,
    auditor: `/app/auditor?cycleId=${cycle?.id}`,
    stewardship: `/app/stewardship?cycleId=${cycle?.id}`,
  };

  void router.push(destinations[destination]);
}

function openCycle(cycleId: UUID): void {
  operationalContext.selectCropCycle(cycleId);
  void router.push(`/app/crop-cycles/${cycleId}`);
}

async function load(): Promise<void> {
  isLoading.value = true;
  loadError.value = null;
  sessions.value = [];
  stages.value = [];

  try {
    const [fieldData, cycleData] = await Promise.all([
      api.getField(fieldId.value),
      api.listCropCycles(fieldId.value),
    ]);

    field.value = fieldData;
    cycles.value = cycleData;

    try {
      await operationalContext.load();
      operationalContext.selectField(fieldData.id);
    } catch {
      // The detail page can still operate with its own field and cycle payloads.
    }

    const cycle = currentCycle.value;
    if (!cycle) return;

    operationalContext.selectCropCycle(cycle.id);

    const [sessionResult, stageResult] = await Promise.allSettled([
      api.listScoutingSessions(cycle.id),
      api.getStageGuide(cycle.crop_id),
      catalog.load(cycle.crop_id),
    ]);

    if (sessionResult.status === 'fulfilled') sessions.value = sessionResult.value;
    if (stageResult.status === 'fulfilled') stages.value = stageResult.value;

  } catch (cause) {
    loadError.value =
      cause instanceof Error ? cause.message : 'Não foi possível carregar o painel do talhão.';
  } finally {
    isLoading.value = false;
  }
}

onMounted(load);
</script>

<template>
  <div class="app-page field-detail-page">
    <LoadingPanel v-if="isLoading" class="card" :rows="6" />

    <section v-else-if="loadError && !field" class="card load-error">
      <TriangleAlert :size="26" />
      <h1>Não foi possível abrir o talhão</h1>
      <p>{{ loadError }}</p>
      <button class="button button-secondary" type="button" @click="load">Tentar novamente</button>
    </section>

    <template v-else-if="field">
      <header class="page-header field-page-header">
        <div>
          <button class="back-link" type="button" @click="router.push('/app/fields')">
            <ArrowLeft :size="16" /> Talhões
          </button>
          <span class="page-kicker"><MapPinned :size="15" /> {{ field.external_code ?? 'Sem código externo' }}</span>
          <h1 class="page-title">{{ field.name }}</h1>
          <p class="page-description">
            {{ field.description_i18n?.['pt-BR'] ?? 'Mapa, safra, fenologia e histórico operacional reunidos em um único painel.' }}
          </p>
        </div>
        <div class="page-actions">
          <StatusBadge :status="field.registration_status" />
          <button class="button button-secondary" type="button" @click="router.push('/app/crop-cycles')">
            <CalendarDays :size="17" /> Ver ciclos
          </button>
          <button
            class="button button-primary"
            type="button"
            @click="router.push({ path: '/app/crop-cycles/new', query: { fieldId: field.id } })"
          >
            <CalendarPlus :size="17" /> Novo ciclo
          </button>
        </div>
      </header>

      <section class="field-command-grid">
        <article class="card field-map-card">
          <FieldBoundaryPreview :geometry="field.boundary_geojson" :height="390" :label="field.name" />
          <div class="map-field-label">
            <span>Talhão operacional</span>
            <strong>{{ field.name }}</strong>
            <small>{{ formatArea(fieldArea) }} · {{ field.jurisdiction_code }}</small>
          </div>
        </article>

        <aside class="field-command-card card">
          <div class="command-cover">
            <div>
              <span>Ciclo em foco</span>
              <strong>{{ currentCycle?.season_code ?? 'Sem ciclo agrícola' }}</strong>
            </div>
            <b>{{ currentCycle?.dae ?? '—' }} <small>DAE</small></b>
          </div>

          <div class="command-body">
            <div class="stage-highlight">
              <span class="stage-icon"><Sprout :size="20" /></span>
              <div>
                <small>Estádio estimado</small>
                <strong>{{ currentCycle ? currentStageName : 'Aguardando ciclo' }}</strong>
              </div>
            </div>

            <dl>
              <div><dt>Cultivar</dt><dd>{{ catalog.cultivarName(currentCycle?.cultivar_id) }}</dd></div>
              <div><dt>Tecnologia</dt><dd>{{ catalog.stackName(currentCycle?.technology_stack_id) }}</dd></div>
              <div><dt>Plantio</dt><dd>{{ formatDate(currentCycle?.planting_date) }}</dd></div>
              <div><dt>Status</dt><dd><StatusBadge :status="currentCycle?.status" /></dd></div>
            </dl>

            <button
              class="button button-secondary command-action"
              type="button"
              :disabled="!currentCycle"
              @click="currentCycle && openCycle(currentCycle.id)"
            >
              Abrir ciclo agrícola
            </button>
          </div>
        </aside>
      </section>

      <section class="grid grid-4 field-metrics">
        <MetricCard label="Área do talhão" :value="formatArea(fieldArea)" description="Limite territorial atual" :icon="MapPinned" />
        <MetricCard label="Ciclos registrados" :value="cycles.length" description="Histórico de safras" :icon="CalendarDays" tone="blue" />
        <MetricCard label="Observações" :value="totalObservations" description="Registros no ciclo atual" :icon="Radar" tone="neutral" />
        <MetricCard label="Detecções" :value="totalDetections" description="Pontos que exigem revisão" :icon="Activity" :tone="totalDetections ? 'amber' : 'green'" />
      </section>

      <FieldDecisionCenter
        class="field-decision"
        :context-ready="Boolean(currentCycle)"
        :season-code="currentCycle?.season_code"
        :dae="currentCycle?.dae"
        :stage-name="currentStageName"
        :observation-count="totalObservations"
        :detected-count="totalDetections"
        :has-technology-stack="Boolean(currentCycle?.technology_stack_id)"
        @navigate="navigateDecision"
      />

      <section class="field-detail-grid">
        <article class="card scouting-card">
          <div class="card-header">
            <div>
              <span class="section-eyebrow"><Microscope :size="14" /> Campo</span>
              <h2 class="card-title">Scouting recente</h2>
              <p class="card-subtitle">Sessões vinculadas ao ciclo em foco.</p>
            </div>
            <button
              class="button button-secondary compact-button"
              type="button"
              :disabled="!currentCycle"
              @click="navigateDecision('scouting')"
            >
              Novo scouting
            </button>
          </div>
          <div class="card-body">
            <EmptyState
              v-if="!latestSessions.length"
              title="Sem sessões de scouting"
              description="Inicie o primeiro monitoramento para alimentar a central de decisão."
              action-label="Criar scouting"
              @action="navigateDecision('scouting')"
            />
            <div v-else class="session-list">
              <button
                v-for="session in latestSessions"
                :key="session.id"
                type="button"
                @click="router.push(`/app/scouting/sessions/${session.id}`)"
              >
                <span class="session-icon"><Microscope :size="18" /></span>
                <span class="session-copy">
                  <strong>{{ formatDateTime(session.started_at) }}</strong>
                  <small>{{ session.observation_count }} observações · {{ session.detected_count }} detecções</small>
                </span>
                <StatusBadge :status="session.status" />
              </button>
            </div>
          </div>
        </article>

        <article class="card history-card">
          <div class="card-header">
            <div>
              <span class="section-eyebrow"><Clock3 :size="14" /> Histórico</span>
              <h2 class="card-title">Linha do tempo das safras</h2>
              <p class="card-subtitle">Ciclos agrícolas vinculados ao talhão.</p>
            </div>
          </div>
          <div class="card-body">
            <EmptyState
              v-if="!cycles.length"
              title="Sem histórico agrícola"
              description="O primeiro ciclo aparecerá aqui após o cadastro."
            />
            <FieldCycleTimeline
              v-else
              :cycles="cycles"
              :selected-cycle-id="currentCycle?.id"
              @open="openCycle"
            />
          </div>
        </article>
      </section>

      <section class="card territory-card">
        <div class="card-header">
          <div>
            <span class="section-eyebrow"><ShieldCheck :size="14" /> Cadastro permanente</span>
            <h2 class="card-title">Identidade territorial</h2>
            <p class="card-subtitle">Dados estáveis usados em mapas, rastreabilidade e auditoria.</p>
          </div>
          <StatusBadge :status="field.registration_status" />
        </div>
        <div class="card-body territory-grid">
          <div><span>Área calculada</span><strong>{{ formatArea(field.calculated_area_ha) }}</strong></div>
          <div><span>Área declarada</span><strong>{{ formatArea(field.declared_area_ha) }}</strong></div>
          <div><span>Jurisdição</span><strong>{{ field.jurisdiction_code }}</strong></div>
          <div><span>Fuso horário</span><strong>{{ field.timezone }}</strong></div>
          <div><span>Safra atual</span><strong>{{ field.current_season_code ?? currentCycle?.season_code ?? 'Sem safra' }}</strong></div>
          <div><span>Geometria</span><strong>{{ field.boundary_geojson ? 'Limite espacial cadastrado' : 'Sem limite espacial' }}</strong></div>
        </div>
      </section>
    </template>
  </div>
</template>

<style scoped>
.field-detail-page { padding-bottom: 70px; }
.back-link {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  margin-bottom: 13px;
  padding: 0;
  cursor: pointer;
  color: var(--ink-500);
  background: transparent;
  font-size: .78rem;
}
.field-page-header .page-actions { align-items: center; }
.field-command-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.55fr) minmax(320px, .55fr);
  gap: 18px;
  margin-bottom: 18px;
}
.field-map-card { position: relative; overflow: hidden; padding: 11px; }
.map-field-label {
  position: absolute;
  bottom: 26px;
  left: 27px;
  display: grid;
  min-width: 230px;
  gap: 3px;
  padding: 12px 14px;
  border: 1px solid rgb(255 255 255 / 70%);
  border-radius: 13px;
  color: var(--ink-900);
  background: rgb(255 255 255 / 88%);
  box-shadow: var(--shadow-md);
  backdrop-filter: blur(12px);
}
.map-field-label span,
.section-eyebrow {
  color: var(--green-700);
  font-size: .63rem;
  font-weight: 850;
  letter-spacing: .09em;
  text-transform: uppercase;
}
.map-field-label strong { font-size: .86rem; }
.map-field-label small { color: var(--ink-500); font-size: .68rem; }
.field-command-card { overflow: hidden; }
.command-cover {
  display: flex;
  min-height: 130px;
  align-items: flex-end;
  justify-content: space-between;
  gap: 16px;
  padding: 22px;
  color: #fff;
  background:
    radial-gradient(circle at 85% 15%, rgb(255 255 255 / 18%), transparent 10rem),
    linear-gradient(145deg, var(--green-900), var(--green-600));
}
.command-cover span { display: block; margin-bottom: 7px; font-size: .65rem; font-weight: 820; letter-spacing: .08em; text-transform: uppercase; opacity: .75; }
.command-cover strong { display: block; font-size: 1.08rem; }
.command-cover b { font-size: 2rem; letter-spacing: -.05em; }
.command-cover b small { font-size: .58rem; letter-spacing: .04em; }
.command-body { display: grid; gap: 16px; padding: 18px; }
.stage-highlight { display: flex; align-items: center; gap: 11px; padding: 12px; border-radius: 13px; background: var(--green-50); }
.stage-icon { display: grid; width: 39px; height: 39px; place-items: center; border-radius: 12px; color: var(--green-800); background: var(--green-100); }
.stage-highlight small { display: block; margin-bottom: 3px; color: var(--ink-500); font-size: .65rem; }
.stage-highlight strong { font-size: .8rem; }
.command-body dl { display: grid; gap: 11px; margin: 0; }
.command-body dl > div { display: grid; gap: 3px; }
.command-body dt { color: var(--ink-500); font-size: .64rem; }
.command-body dd { margin: 0; font-size: .75rem; font-weight: 760; line-height: 1.4; }
.command-action { width: 100%; }
.field-metrics { margin-bottom: 18px; }
.field-decision { margin-bottom: 18px; }
.field-detail-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.2fr) minmax(320px, .8fr);
  gap: 18px;
  margin-bottom: 18px;
}
.section-eyebrow { display: inline-flex; align-items: center; gap: 6px; margin-bottom: 6px; }
.compact-button { min-height: 36px; padding: 0 12px; font-size: .72rem; }
.session-list { display: grid; gap: 8px; }
.session-list button {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto;
  align-items: center;
  gap: 11px;
  width: 100%;
  padding: 11px;
  border: 1px solid var(--line);
  border-radius: 12px;
  cursor: pointer;
  color: var(--ink-900);
  background: var(--surface-muted);
  text-align: left;
  transition: 150ms ease;
}
.session-list button:hover { border-color: var(--green-300); background: var(--green-50); }
.session-icon { display: grid; width: 36px; height: 36px; place-items: center; border-radius: 11px; color: var(--green-800); background: var(--green-100); }
.session-copy { min-width: 0; }
.session-copy strong { display: block; margin-bottom: 4px; font-size: .76rem; }
.session-copy small { color: var(--ink-500); font-size: .66rem; }
.territory-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 18px; }
.territory-grid div { display: grid; gap: 4px; padding: 12px; border-radius: 12px; background: var(--surface-muted); }
.territory-grid span { color: var(--ink-500); font-size: .68rem; }
.territory-grid strong { font-size: .78rem; line-height: 1.4; }
.load-error { display: grid; min-height: 360px; justify-items: center; place-items: center; align-content: center; gap: 10px; padding: 30px; text-align: center; }
.load-error p { color: var(--ink-500); }
@media (max-width: 1120px) {
  .field-command-grid,
  .field-detail-grid { grid-template-columns: 1fr; }
  .field-metrics { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-width: 760px) {
  .field-page-header { display: grid; }
  .field-page-header .page-actions { justify-content: flex-start; }
  .field-metrics,
  .territory-grid { grid-template-columns: 1fr 1fr; }
  .map-field-label { right: 26px; min-width: 0; }
}
@media (max-width: 520px) {
  .field-metrics,
  .territory-grid { grid-template-columns: 1fr; }
  .session-list button { grid-template-columns: auto minmax(0, 1fr); }
  .session-list button > :last-child { grid-column: 2; justify-self: start; }
}
</style>
