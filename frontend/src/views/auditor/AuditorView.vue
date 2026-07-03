<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue';
import { AlertTriangle, CheckCircle2, ClipboardCheck, Clock3, LoaderCircle, Play, ShieldAlert } from '@lucide/vue';
import { useRoute } from 'vue-router';

import StatusBadge from '@/components/common/StatusBadge.vue';
import { usePolling } from '@/composables/usePolling';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import { useUiStore } from '@/stores/ui';
import type { AssessmentCreate, AssessmentDetail, AssessmentStatus, CropCycleResponse, FieldResponse, ScoutingObservationResponse, ScoutingSessionResponse } from '@/types/domain';
import { formatDateTime } from '@/utils/format';
import { localizedText } from '@/utils/i18n';

const route = useRoute();
const catalog = useCatalogStore();
const ui = useUiStore();
const fields = ref<FieldResponse[]>([]);
const cycles = ref<CropCycleResponse[]>([]);
const sessions = ref<ScoutingSessionResponse[]>([]);
const observations = ref<ScoutingObservationResponse[]>([]);
const selectedCycleId = ref(typeof route.query.cycleId === 'string' ? route.query.cycleId : '');
const selectedObservationId = ref(typeof route.query.observationId === 'string' ? route.query.observationId : '');
const targetId = ref(typeof route.query.targetId === 'string' ? route.query.targetId : '');
const applicationMode = ref('OVER_THE_TOP');
const plannedAt = ref(new Date(Date.now() + 86400000).toISOString().slice(0, 16));
const weatherAvailable = ref(true);
const windSpeed = ref<number | null>(null);
const temperature = ref<number | null>(null);
const relativeHumidity = ref<number | null>(null);
const notes = ref('');
const isSubmitting = ref(false);
const assessmentId = ref<string | null>(null);
const detail = ref<AssessmentDetail | null>(null);

const selectedCycle = computed(() => cycles.value.find((cycle) => cycle.id === selectedCycleId.value));
const selectedField = computed(() => fields.value.find((field) => field.id === selectedCycle.value?.field_id));

const polling = usePolling<AssessmentStatus>(
  async () => {
    if (!assessmentId.value) throw new Error('Avaliação não iniciada.');
    return api.getAssessmentStatus(assessmentId.value);
  },
  (status) => ['COMPLETED', 'FAILED', 'CANCELED', 'EXPIRED'].includes(status.status),
  1000,
);

watch(
  () => polling.value.value,
  async (status) => {
    if (status?.status === 'COMPLETED' && assessmentId.value) detail.value = await api.getAssessment(assessmentId.value);
  },
);

watch(selectedCycleId, async (cycleId) => {
  sessions.value = cycleId ? await api.listScoutingSessions(cycleId) : [];
  const groups = await Promise.all(sessions.value.map((session) => api.listObservations(session.id)));
  observations.value = groups.flat();
  if (!selectedObservationId.value && observations.value.length) selectedObservationId.value = observations.value.find((item) => item.observation_state === 'DETECTED')?.id ?? '';
  const observation = observations.value.find((item) => item.id === selectedObservationId.value);
  if (observation) targetId.value = observation.biological_target_id;
});

watch(selectedObservationId, (id) => {
  const observation = observations.value.find((item) => item.id === id);
  if (observation) targetId.value = observation.biological_target_id;
});

onMounted(async () => {
  [cycles.value, fields.value] = await Promise.all([api.listCropCycles(), api.listFields()]);
  await catalog.load(cycles.value[0]?.crop_id);
  if (!selectedCycleId.value) selectedCycleId.value = cycles.value.find((item) => item.status === 'ACTIVE')?.id ?? cycles.value[0]?.id ?? '';
});

async function submit(): Promise<void> {
  if (!selectedCycleId.value || !targetId.value) {
    ui.notify({ tone: 'warning', title: 'Contexto incompleto', description: 'Selecione o ciclo e o alvo biológico.' });
    return;
  }
  isSubmitting.value = true;
  detail.value = null;
  polling.value.value = null;
  try {
    const payload: AssessmentCreate = {
      biological_target_id: targetId.value,
      scouting_observation_id: selectedObservationId.value || null,
      application_mode: applicationMode.value,
      planned_at: new Date(plannedAt.value).toISOString(),
      weather_snapshot: weatherAvailable.value
        ? { provider: 'manual-part5b', wind_speed_kmh: windSpeed.value, temperature_c: temperature.value, relative_humidity_pct: relativeHumidity.value, captured_at: new Date().toISOString() }
        : null,
      notes: notes.value || null,
    };
    const accepted = await api.submitAssessment(selectedCycleId.value, payload);
    assessmentId.value = accepted.assessment_id;
    polling.start();
    ui.notify({ tone: 'info', title: 'Avaliação enfileirada', description: 'O Auditor está processando as camadas de decisão.' });
  } catch (cause) {
    ui.notify({ tone: 'danger', title: 'Falha ao iniciar auditoria', description: cause instanceof Error ? cause.message : undefined });
  } finally { isSubmitting.value = false; }
}

function decisionIcon(decision: string | null | undefined) {
  if (decision === 'ELIGIBLE') return CheckCircle2;
  if (decision === 'BLOCKED') return ShieldAlert;
  return AlertTriangle;
}
</script>

<template>
  <div class="app-page auditor-page">
    <header class="page-header">
      <div><span class="page-kicker"><ClipboardCheck :size="15" /> Motor de decisão V2</span><h1 class="page-title">Auditor Técnico</h1><p class="page-description">Avalie uma intervenção por interseção de regras: alvo, limiar, registro, bula, genética, modalidade, cut-off, mistura, clima, histórico, carryover e stewardship.</p></div>
    </header>

    <section class="auditor-layout">
      <form class="card auditor-form" @submit.prevent="submit">
        <div class="card-header"><div><h2 class="card-title">Contexto da avaliação</h2><p class="card-subtitle">Dados informados pelo responsável técnico</p></div></div>
        <div class="card-body form-grid">
          <label class="field-group form-span-2"><span class="field-label">Ciclo agrícola *</span><select v-model="selectedCycleId" class="select"><option value="">Selecione</option><option v-for="cycle in cycles" :key="cycle.id" :value="cycle.id">{{ fields.find((field) => field.id === cycle.field_id)?.name }} · {{ cycle.season_code }} · {{ cycle.dae ?? '—' }} DAE</option></select></label>
          <label class="field-group form-span-2"><span class="field-label">Observação de scouting</span><select v-model="selectedObservationId" class="select"><option value="">Avaliação sem observação vinculada</option><option v-for="observation in observations" :key="observation.id" :value="observation.id">{{ catalog.targetName(observation.biological_target_id) }} · {{ observation.observation_state }} · {{ formatDateTime(observation.observed_at) }}</option></select></label>
          <label class="field-group"><span class="field-label">Alvo biológico *</span><select v-model="targetId" class="select"><option value="">Selecione</option><option v-for="target in catalog.targets" :key="target.id" :value="target.id">{{ target.common_names_i18n?.['pt-BR'] ?? target.scientific_name }}</option></select></label>
          <label class="field-group"><span class="field-label">Modalidade planejada</span><select v-model="applicationMode" class="select"><option>OVER_THE_TOP</option><option>DIRECTED_SPRAY</option><option>HOODED_SPRAY</option><option>POST_EMERGENCE_BROADCAST</option><option>PRE_EMERGENCE</option><option>FOLIAR_APPLICATION</option><option>SOIL_APPLICATION</option><option>DESICCATION</option><option>DEFOLIATION</option></select></label>
          <label class="field-group form-span-2"><span class="field-label">Data e hora planejadas</span><input v-model="plannedAt" class="input" type="datetime-local" /></label>
          <label class="weather-toggle form-span-2"><input v-model="weatherAvailable" type="checkbox" /><span><strong>Tenho um snapshot climático</strong><small>O motor não inventa limites: os valores serão cruzados com regras publicadas.</small></span></label>
          <template v-if="weatherAvailable">
            <label class="field-group"><span class="field-label">Vento (km/h)</span><input v-model.number="windSpeed" class="input" type="number" step="0.1" placeholder="Opcional" /></label>
            <label class="field-group"><span class="field-label">Temperatura (°C)</span><input v-model.number="temperature" class="input" type="number" step="0.1" placeholder="Opcional" /></label>
            <label class="field-group"><span class="field-label">Umidade relativa (%)</span><input v-model.number="relativeHumidity" class="input" type="number" min="0" max="100" step="1" placeholder="Opcional" /></label>
          </template>
          <label class="field-group form-span-2"><span class="field-label">Notas</span><textarea v-model="notes" class="textarea" placeholder="Objetivo da intervenção, restrições operacionais, observações do responsável..." /></label>
        </div>
        <footer class="auditor-footer"><button class="button button-primary" type="submit" :disabled="isSubmitting || polling.isPolling.value"><Play :size="17" /> {{ isSubmitting ? 'Enfileirando...' : polling.isPolling.value ? 'Processando...' : 'Executar auditoria' }}</button></footer>
      </form>

      <aside class="card context-card">
        <div class="card-header"><div><h2 class="card-title">Contexto resolvido</h2><p class="card-subtitle">Informações herdadas do ciclo</p></div></div>
        <div class="card-body context-list">
          <div><span>Talhão</span><strong>{{ selectedField?.name ?? 'Selecione o ciclo' }}</strong></div>
          <div><span>Cultivar</span><strong>{{ catalog.cultivarName(selectedCycle?.cultivar_id) }}</strong></div>
          <div><span>Technology stack</span><strong>{{ catalog.stackName(selectedCycle?.technology_stack_id) }}</strong></div>
          <div><span>DAE</span><strong>{{ selectedCycle?.dae ?? '—' }}</strong></div>
          <div><span>Verificação</span><strong>{{ selectedCycle?.cultivar_verification ?? '—' }} / {{ selectedCycle?.stack_verification ?? '—' }}</strong></div>
        </div>
        <div class="fail-closed-note"><ShieldAlert :size="20" /><div><strong>Fail-closed</strong><p>Ausência de evidência não é tratada como permissão.</p></div></div>
      </aside>
    </section>

    <section v-if="assessmentId" class="card result-panel">
      <div class="card-header"><div><h2 class="card-title">Resultado da avaliação</h2><p class="card-subtitle">Assessment {{ assessmentId }}</p></div><StatusBadge :status="detail?.final_decision ?? polling.value.value?.status" /></div>
      <div class="card-body">
        <div v-if="polling.isPolling.value" class="processing-state"><LoaderCircle class="spinner" :size="34" /><h3>Auditor em processamento</h3><p>O worker está avaliando as camadas e persistindo evidências.</p><span><Clock3 :size="15" /> {{ polling.value.value?.status ?? 'QUEUED' }}</span></div>
        <div v-else-if="polling.error.value" class="processing-state error"><ShieldAlert :size="34" /><h3>Falha ao consultar avaliação</h3><p>{{ polling.error.value }}</p></div>
        <div v-else-if="detail" class="result-content">
          <div class="decision-summary" :class="`decision-${detail.final_decision?.toLowerCase()}`"><component :is="decisionIcon(detail.final_decision)" :size="28" /><div><span>Decisão global</span><h3>{{ detail.final_decision?.replaceAll('_', ' ') }}</h3><p>{{ localizedText(detail.decision_summary_i18n) }}</p></div></div>
          <div class="candidate-list">
            <article v-for="candidate in detail.candidates" :key="candidate.candidate_id" class="candidate-card">
              <header><div><strong>{{ candidate.candidate_type.replaceAll('_', ' ') }}</strong><span>{{ candidate.application_mode ?? 'Alternativa integrada' }}</span></div><StatusBadge :status="candidate.decision" /></header>
              <div class="check-list"><div v-for="check in candidate.checks" :key="check.check_code" class="check-row"><component :is="check.status === 'PASSED' ? CheckCircle2 : check.is_blocking ? ShieldAlert : AlertTriangle" :size="17" /><div><strong>{{ check.check_code.replaceAll('_', ' ') }}</strong><span>{{ localizedText(check.message_i18n) }}</span></div><StatusBadge :status="check.status" /></div></div>
            </article>
          </div>
        </div>
      </div>
    </section>
  </div>
</template>

<style scoped>
.auditor-page { display: grid; gap: 18px; }
.auditor-layout { display: grid; grid-template-columns: minmax(0, 1.45fr) minmax(300px, .55fr); gap: 18px; }
.auditor-form { overflow: hidden; }
.auditor-footer { display: flex; justify-content: flex-end; padding: 16px 22px; border-top: 1px solid var(--line); background: var(--surface-muted); }
.weather-toggle { display: flex; align-items: center; gap: 11px; padding: 13px; border: 1px solid var(--line); border-radius: 12px; background: var(--surface-muted); }
.weather-toggle input { width: 18px; height: 18px; accent-color: var(--green-700); }
.weather-toggle span { display: grid; gap: 3px; }
.weather-toggle strong { font-size: .82rem; }
.weather-toggle small { color: var(--ink-500); font-size: .7rem; }
.context-card { align-self: start; overflow: hidden; }
.context-list { display: grid; gap: 14px; }
.context-list div { display: grid; gap: 4px; }
.context-list span { color: var(--ink-500); font-size: .7rem; }
.context-list strong { font-size: .8rem; line-height: 1.45; }
.fail-closed-note { display: flex; gap: 10px; margin: 0 18px 18px; padding: 13px; border-radius: 12px; color: #8b5a13; background: var(--amber-100); }
.fail-closed-note strong { font-size: .8rem; }
.fail-closed-note p { margin: 3px 0 0; font-size: .7rem; line-height: 1.4; }
.result-panel { overflow: hidden; }
.processing-state { display: grid; min-height: 260px; place-items: center; align-content: center; gap: 8px; text-align: center; }
.processing-state p { margin-bottom: 3px; color: var(--ink-500); }
.processing-state span { display: inline-flex; align-items: center; gap: 5px; color: var(--green-700); font-size: .75rem; }
.spinner { color: var(--green-600); animation: spin 1s linear infinite; }
@keyframes spin { to { transform: rotate(360deg); } }
.decision-summary { display: flex; align-items: flex-start; gap: 13px; padding: 18px; border-radius: 15px; color: var(--green-800); background: var(--green-100); }
.decision-summary span { color: var(--ink-500); font-size: .68rem; text-transform: uppercase; letter-spacing: .1em; }
.decision-summary h3 { margin: 4px 0; }
.decision-summary p { margin: 0; color: var(--ink-700); font-size: .8rem; }
.decision-blocked { color: var(--red-600); background: var(--red-100); }
.candidate-list { display: grid; gap: 12px; margin-top: 16px; }
.candidate-card { overflow: hidden; border: 1px solid var(--line); border-radius: 14px; }
.candidate-card > header { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 13px 15px; background: var(--surface-muted); }
.candidate-card header > div { display: grid; gap: 3px; }
.candidate-card header strong { font-size: .8rem; }
.candidate-card header span { color: var(--ink-500); font-size: .68rem; }
.check-list { display: grid; }
.check-row { display: grid; grid-template-columns: auto 1fr auto; align-items: center; gap: 10px; padding: 11px 14px; border-top: 1px solid var(--line); }
.check-row > svg { color: var(--green-600); }
.check-row > div { display: grid; gap: 3px; }
.check-row strong { font-size: .72rem; }
.check-row span { color: var(--ink-500); font-size: .68rem; line-height: 1.4; }
@media (max-width: 930px) { .auditor-layout { grid-template-columns: 1fr; } }
</style>
