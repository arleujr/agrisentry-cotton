<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { ArrowLeft, ClipboardCheck, MapPin, Microscope } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import LoadingPanel from '@/components/common/LoadingPanel.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import type { CropCycleResponse, ScoutingObservationResponse, ScoutingSessionResponse } from '@/types/domain';
import { formatDateTime } from '@/utils/format';

const route = useRoute();
const router = useRouter();
const catalog = useCatalogStore();
const session = ref<ScoutingSessionResponse | null>(null);
const cycle = ref<CropCycleResponse | null>(null);
const observations = ref<ScoutingObservationResponse[]>([]);
const isLoading = ref(true);
const id = computed(() => String(route.params.sessionId));

onMounted(async () => {
  try {
    const cycles = await api.listCropCycles();
    const sessionLists = await Promise.all(cycles.map((item) => api.listScoutingSessions(item.id)));
    session.value = sessionLists.flat().find((item) => item.id === id.value) ?? null;
    if (session.value) {
      cycle.value = cycles.find((item) => item.id === session.value?.crop_cycle_id) ?? null;
      observations.value = await api.listObservations(session.value.id);
      await catalog.load(cycle.value?.crop_id);
    }
  } finally { isLoading.value = false; }
});
</script>

<template>
  <div class="app-page">
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <template v-else-if="session">
      <header class="page-header"><div><button class="back-link" type="button" @click="router.push('/app/scouting')"><ArrowLeft :size="16" /> Scouting</button><span class="page-kicker"><Microscope :size="15" /> Sessão de campo</span><h1 class="page-title">{{ formatDateTime(session.started_at) }}</h1><p class="page-description">{{ session.observation_count }} observações registradas no ciclo {{ cycle?.season_code }}.</p></div><div class="page-actions"><StatusBadge :status="session.status" /><button class="button button-primary" type="button" @click="router.push({ path: '/app/auditor', query: { cycleId: cycle?.id, observationId: observations.find((item) => item.observation_state === 'DETECTED')?.id } })"><ClipboardCheck :size="17" /> Auditar detecção</button></div></header>
      <section class="grid grid-3 session-stats"><article class="card stat"><span>Observações</span><strong>{{ session.observation_count }}</strong></article><article class="card stat"><span>Detecções</span><strong>{{ session.detected_count }}</strong></article><article class="card stat"><span>Taxa de detecção</span><strong>{{ session.observation_count ? Math.round((session.detected_count / session.observation_count) * 100) : 0 }}%</strong></article></section>
      <section class="observation-list">
        <article v-for="observation in observations" :key="observation.id" class="card observation">
          <div class="observation-header"><div class="target-icon"><Microscope :size="20" /></div><div><h2>{{ catalog.targetName(observation.biological_target_id) }}</h2><p>{{ formatDateTime(observation.observed_at) }}</p></div><StatusBadge :status="observation.observation_state" /></div>
          <div class="observation-body"><div><span>Localização</span><strong><MapPin :size="14" /> {{ observation.point_geojson ? 'Coordenada registrada' : 'Sem coordenada' }}</strong></div><div><span>Medições</span><strong>{{ observation.measurements.length }} métrica(s)</strong></div><div><span>Notas</span><strong>{{ observation.notes_i18n?.['pt-BR'] ?? 'Sem observações adicionais' }}</strong></div></div>
        </article>
      </section>
    </template>
  </div>
</template>

<style scoped>
.back-link { display: inline-flex; align-items: center; gap: 6px; margin-bottom: 13px; padding: 0; cursor: pointer; color: var(--ink-500); background: transparent; font-size: .78rem; }
.session-stats { margin-bottom: 18px; }
.stat { display: grid; min-height: 105px; align-content: center; gap: 5px; padding: 20px; }
.stat span { color: var(--ink-500); font-size: .72rem; }
.stat strong { font-size: 1.5rem; }
.observation-list { display: grid; gap: 12px; }
.observation { overflow: hidden; }
.observation-header { display: grid; grid-template-columns: auto 1fr auto; align-items: center; gap: 12px; padding: 16px; border-bottom: 1px solid var(--line); }
.target-icon { display: grid; width: 42px; height: 42px; place-items: center; border-radius: 13px; color: var(--green-800); background: var(--green-100); }
.observation-header h2 { margin-bottom: 3px; font-size: .94rem; }
.observation-header p { margin: 0; color: var(--ink-500); font-size: .72rem; }
.observation-body { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; padding: 16px; }
.observation-body div { display: grid; gap: 5px; }
.observation-body span { color: var(--ink-500); font-size: .7rem; }
.observation-body strong { display: flex; align-items: center; gap: 5px; font-size: .77rem; font-weight: 700; line-height: 1.45; }
@media (max-width: 700px) { .observation-body { grid-template-columns: 1fr; } }
</style>
