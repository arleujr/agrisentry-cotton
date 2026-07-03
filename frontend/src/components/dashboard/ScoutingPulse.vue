<script setup lang="ts">
import { computed } from 'vue';
import {
  ArrowRight,
  CheckCircle2,
  CircleAlert,
  HelpCircle,
  MapPin,
  Radar,
} from '@lucide/vue';

import type {
  ScoutingObservationResponse,
  ScoutingSessionResponse,
  UUID,
} from '@/types/domain';
import { formatDateTime } from '@/utils/format';

const props = withDefaults(
  defineProps<{
    sessions: ScoutingSessionResponse[];
    observations: ScoutingObservationResponse[];
    targetNames?: Record<UUID, string>;
  }>(),
  { targetNames: () => ({}) },
);

const emit = defineEmits<{
  open: [sessionId: UUID];
}>();

const sessionIds = computed(() => new Set(props.sessions.map((session) => session.id)));
const recentObservations = computed(() =>
  [...props.observations]
    .filter((observation) => sessionIds.value.has(observation.scouting_session_id))
    .sort(
      (left, right) =>
        new Date(right.observed_at).getTime() - new Date(left.observed_at).getTime(),
    )
    .slice(0, 4),
);

function targetName(observation: ScoutingObservationResponse): string {
  return props.targetNames[observation.biological_target_id] ?? 'Alvo monitorado';
}

function stateLabel(state: string): string {
  const labels: Record<string, string> = {
    DETECTED: 'Detectado',
    NOT_DETECTED: 'Não detectado',
    RESOLVED: 'Resolvido',
    UNKNOWN: 'Não classificado',
  };
  return labels[state] ?? state;
}

function stateTone(state: string): string {
  if (state === 'DETECTED') return 'warning';
  if (state === 'NOT_DETECTED' || state === 'RESOLVED') return 'success';
  return 'neutral';
}

function stateIcon(state: string) {
  if (state === 'DETECTED') return CircleAlert;
  if (state === 'NOT_DETECTED' || state === 'RESOLVED') return CheckCircle2;
  return HelpCircle;
}
</script>

<template>
  <section class="card scouting-pulse" aria-labelledby="scouting-pulse-title">
    <header class="pulse-header">
      <div>
        <span class="rail-eyebrow"><Radar :size="14" /> Pulso de campo</span>
        <h2 id="scouting-pulse-title">Scouting recente</h2>
        <p>Últimos registros georreferenciados do ciclo.</p>
      </div>
      <span class="pulse-count">{{ observations.length }}</span>
    </header>

    <div v-if="recentObservations.length" class="pulse-list">
      <button
        v-for="observation in recentObservations"
        :key="observation.id"
        class="pulse-item"
        type="button"
        @click="emit('open', observation.scouting_session_id)"
      >
        <span class="pulse-status" :class="`tone-${stateTone(observation.observation_state)}`">
          <component :is="stateIcon(observation.observation_state)" :size="17" />
        </span>
        <span class="pulse-copy">
          <strong>{{ targetName(observation) }}</strong>
          <small>
            <MapPin :size="12" />
            {{ stateLabel(observation.observation_state) }} · {{ formatDateTime(observation.observed_at) }}
          </small>
        </span>
        <ArrowRight :size="16" class="pulse-arrow" />
      </button>
    </div>

    <div v-else class="pulse-empty">
      <Radar :size="24" />
      <strong>Nenhuma observação localizada</strong>
      <span>Registros com coordenadas aparecerão no mapa e neste painel.</span>
    </div>
  </section>
</template>

<style scoped>
.scouting-pulse { overflow: hidden; }
.pulse-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 14px;
  padding: 18px 18px 14px;
  border-bottom: 1px solid var(--line);
}
.rail-eyebrow {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  margin-bottom: 5px;
  color: var(--green-700);
  font-size: .65rem;
  font-weight: 850;
  letter-spacing: .1em;
  text-transform: uppercase;
}
.pulse-header h2 { margin: 0 0 4px; font-size: .98rem; }
.pulse-header p { margin: 0; color: var(--ink-500); font-size: .71rem; line-height: 1.4; }
.pulse-count {
  display: grid;
  min-width: 31px;
  height: 31px;
  place-items: center;
  border-radius: 10px;
  color: var(--green-800);
  background: var(--green-100);
  font-size: .76rem;
  font-weight: 850;
}
.pulse-list { display: grid; padding: 7px; }
.pulse-item {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto;
  align-items: center;
  gap: 10px;
  width: 100%;
  padding: 10px;
  border-radius: 11px;
  cursor: pointer;
  color: var(--ink-900);
  background: transparent;
  text-align: left;
  transition: 150ms ease;
}
.pulse-item:hover { background: var(--surface-muted); }
.pulse-status {
  display: grid;
  width: 34px;
  height: 34px;
  place-items: center;
  border-radius: 10px;
}
.tone-warning { color: #8b5a13; background: var(--amber-100); }
.tone-success { color: var(--green-700); background: var(--green-100); }
.tone-neutral { color: var(--ink-500); background: var(--surface-muted); }
.pulse-copy { min-width: 0; }
.pulse-copy strong {
  display: block;
  overflow: hidden;
  margin-bottom: 4px;
  font-size: .78rem;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.pulse-copy small {
  display: flex;
  align-items: center;
  gap: 4px;
  color: var(--ink-500);
  font-size: .65rem;
  line-height: 1.35;
}
.pulse-arrow { color: var(--ink-300); }
.pulse-empty {
  display: grid;
  justify-items: center;
  gap: 7px;
  padding: 24px 18px;
  color: var(--ink-500);
  text-align: center;
}
.pulse-empty strong { color: var(--ink-800); font-size: .8rem; }
.pulse-empty span { max-width: 250px; font-size: .7rem; line-height: 1.45; }
</style>
