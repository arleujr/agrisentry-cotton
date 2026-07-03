<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { MapPin, Microscope, Plus, Save, Trash2 } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import { useUiStore } from '@/stores/ui';
import type { CropCycleResponse, FieldResponse, ScoutingObservationCreate } from '@/types/domain';

interface DraftObservation extends ScoutingObservationCreate { localId: string; metricValue?: number | null; sampleCount?: number | null; }

const route = useRoute();
const router = useRouter();
const catalog = useCatalogStore();
const ui = useUiStore();
const cycles = ref<CropCycleResponse[]>([]);
const fields = ref<FieldResponse[]>([]);
const cycleId = ref(typeof route.query.cycleId === 'string' ? route.query.cycleId : '');
const startedAt = ref(new Date().toISOString().slice(0, 16));
const notes = ref('');
const observations = ref<DraftObservation[]>([newObservation()]);
const isSaving = ref(false);

const selectedCycle = computed(() => cycles.value.find((item) => item.id === cycleId.value));
function fieldName(fieldId: string): string { return fields.value.find((item) => item.id === fieldId)?.name ?? 'Talhão'; }
function newObservation(): DraftObservation {
  return {
    localId: crypto.randomUUID(), biological_target_id: '', sampling_method_id: null, observation_state: 'DETECTED', observed_at: new Date().toISOString().slice(0, 16), longitude: -44.9975, latitude: -14.9975, evidence_metadata: {}, notes_i18n: { 'pt-BR': '' }, measurements: [], metricValue: null, sampleCount: null,
  };
}
function addObservation(): void { observations.value.push(newObservation()); }
function removeObservation(id: string): void { if (observations.value.length > 1) observations.value = observations.value.filter((item) => item.localId !== id); }

onMounted(async () => {
  [cycles.value, fields.value] = await Promise.all([api.listCropCycles(), api.listFields()]);
  await catalog.load(cycles.value[0]?.crop_id);
  if (!cycleId.value) cycleId.value = cycles.value.find((item) => item.status === 'ACTIVE')?.id ?? cycles.value[0]?.id ?? '';
});

async function save(): Promise<void> {
  if (!cycleId.value || observations.value.some((item) => !item.biological_target_id)) {
    ui.notify({ tone: 'warning', title: 'Complete os dados', description: 'Selecione o ciclo e o alvo de cada observação.' }); return;
  }
  isSaving.value = true;
  try {
    const session = await api.createScoutingSession(cycleId.value, { started_at: new Date(startedAt.value).toISOString(), status: 'COMPLETED', completed_at: new Date().toISOString(), method_summary: { source: 'part5b' }, notes_i18n: { 'pt-BR': notes.value } });
    for (const draft of observations.value) {
      const metric = catalog.monitoringMetrics[0];
      const payload: ScoutingObservationCreate = {
        biological_target_id: draft.biological_target_id,
        sampling_method_id: draft.sampling_method_id ?? catalog.samplingMethods[0]?.id ?? null,
        observation_state: draft.observation_state,
        observed_at: new Date(draft.observed_at).toISOString(),
        longitude: draft.longitude,
        latitude: draft.latitude,
        evidence_metadata: { source: 'part5b', photo_pending: true },
        notes_i18n: draft.notes_i18n,
        measurements: metric && draft.metricValue != null ? [{ monitoring_metric_id: metric.id, numeric_value: draft.metricValue, sample_count: draft.sampleCount ?? null }] : [],
      };
      await api.createObservation(session.id, payload);
    }
    ui.notify({ tone: 'success', title: 'Scouting registrado', description: `${observations.value.length} observações foram vinculadas ao ciclo.` });
    await router.replace(`/app/scouting/sessions/${session.id}`);
  } catch (cause) {
    ui.notify({ tone: 'danger', title: 'Falha ao registrar scouting', description: cause instanceof Error ? cause.message : undefined });
  } finally { isSaving.value = false; }
}
</script>

<template>
  <div class="app-page">
    <header class="page-header"><div><span class="page-kicker"><Microscope :size="15" /> Registro de campo</span><h1 class="page-title">Nova sessão de scouting</h1><p class="page-description">Registre múltiplos alvos e métricas em uma única visita ao talhão.</p></div><button class="button button-primary" type="button" :disabled="isSaving" @click="save"><Save :size="17" /> {{ isSaving ? 'Salvando...' : 'Concluir sessão' }}</button></header>
    <section class="card session-config"><div class="card-body form-grid"><label class="field-group"><span class="field-label">Ciclo agrícola *</span><select v-model="cycleId" class="select"><option value="">Selecione</option><option v-for="cycle in cycles" :key="cycle.id" :value="cycle.id">{{ fieldName(cycle.field_id) }} · {{ cycle.season_code }}</option></select></label><label class="field-group"><span class="field-label">Início da sessão</span><input v-model="startedAt" class="input" type="datetime-local" /></label><label class="field-group form-span-2"><span class="field-label">Notas gerais</span><textarea v-model="notes" class="textarea" placeholder="Condições do caminhamento, clima, acesso, equipe..." /></label></div></section>
    <section class="observation-section">
      <div class="section-heading"><div><span class="page-kicker">Observações</span><h2>{{ observations.length }} registro(s)</h2></div><button class="button button-secondary" type="button" @click="addObservation"><Plus :size="17" /> Adicionar alvo</button></div>
      <article v-for="(observation, index) in observations" :key="observation.localId" class="card observation-card">
        <header><span class="observation-number">{{ index + 1 }}</span><div><strong>Observação de campo</strong><small>Identifique o alvo, estado e localização.</small></div><button class="button button-ghost button-icon" type="button" :disabled="observations.length === 1" @click="removeObservation(observation.localId)"><Trash2 :size="17" /></button></header>
        <div class="card-body form-grid">
          <label class="field-group"><span class="field-label">Alvo biológico *</span><select v-model="observation.biological_target_id" class="select"><option value="">Selecione</option><option v-for="target in catalog.targets" :key="target.id" :value="target.id">{{ target.common_names_i18n?.['pt-BR'] ?? target.scientific_name }}</option></select></label>
          <label class="field-group"><span class="field-label">Estado</span><select v-model="observation.observation_state" class="select"><option>DETECTED</option><option>NOT_DETECTED</option><option>RESOLVED</option><option>UNKNOWN</option></select></label>
          <label class="field-group"><span class="field-label">Método de amostragem</span><select v-model="observation.sampling_method_id" class="select"><option :value="null">Padrão do tenant</option><option v-for="method in catalog.samplingMethods" :key="method.id" :value="method.id">{{ method.names_i18n?.['pt-BR'] ?? method.code }}</option></select></label>
          <label class="field-group"><span class="field-label">Data e hora</span><input v-model="observation.observed_at" class="input" type="datetime-local" /></label>
          <label class="field-group"><span class="field-label">Valor da métrica</span><input v-model.number="observation.metricValue" class="input" type="number" step="0.01" placeholder="Ex.: 4" /></label>
          <label class="field-group"><span class="field-label">Número de amostras</span><input v-model.number="observation.sampleCount" class="input" type="number" min="1" placeholder="Ex.: 10" /></label>
          <label class="field-group"><span class="field-label"><MapPin :size="13" /> Longitude</span><input v-model.number="observation.longitude" class="input" type="number" step="0.0001" /></label>
          <label class="field-group"><span class="field-label"><MapPin :size="13" /> Latitude</span><input v-model.number="observation.latitude" class="input" type="number" step="0.0001" /></label>
          <label class="field-group form-span-2"><span class="field-label">Notas</span><textarea v-model="observation.notes_i18n!['pt-BR']" class="textarea" placeholder="Características de identificação, distribuição e evidências..." /></label>
        </div>
      </article>
    </section>
  </div>
</template>

<style scoped>
.session-config { margin-bottom: 22px; }
.observation-section { display: grid; gap: 14px; }
.section-heading { display: flex; align-items: end; justify-content: space-between; gap: 12px; }
.section-heading h2 { margin-bottom: 0; font-size: 1.3rem; }
.observation-card { overflow: hidden; }
.observation-card > header { display: grid; grid-template-columns: auto 1fr auto; align-items: center; gap: 11px; padding: 15px 18px; border-bottom: 1px solid var(--line); background: var(--surface-muted); }
.observation-number { display: grid; width: 34px; height: 34px; place-items: center; border-radius: 10px; color: #fff; background: var(--green-700); font-size: .78rem; font-weight: 850; }
.observation-card header > div { display: grid; gap: 3px; }
.observation-card header strong { font-size: .84rem; }
.observation-card header small { color: var(--ink-500); font-size: .7rem; }
.field-label { display: inline-flex; align-items: center; gap: 4px; }
@media (max-width: 620px) { .section-heading { align-items: stretch; flex-direction: column; } }
</style>
