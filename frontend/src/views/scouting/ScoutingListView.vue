<script setup lang="ts">
import { onMounted, ref } from 'vue';
import { Microscope, Plus } from '@lucide/vue';
import { useRouter } from 'vue-router';

import EmptyState from '@/components/common/EmptyState.vue';
import LoadingPanel from '@/components/common/LoadingPanel.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import { api } from '@/services/api';
import type { CropCycleResponse, FieldResponse, ScoutingSessionResponse } from '@/types/domain';
import { formatDateTime } from '@/utils/format';

interface SessionRow extends ScoutingSessionResponse {
  cycle?: CropCycleResponse;
  field?: FieldResponse;
}

const router = useRouter();
const rows = ref<SessionRow[]>([]);
const isLoading = ref(true);

onMounted(async () => {
  try {
    const [cycles, fields] = await Promise.all([api.listCropCycles(), api.listFields()]);
    const groups = await Promise.all(cycles.map((cycle) => api.listScoutingSessions(cycle.id)));
    rows.value = groups.flat().map((session) => {
      const cycle = cycles.find((item) => item.id === session.crop_cycle_id);
      return { ...session, cycle, field: fields.find((item) => item.id === cycle?.field_id) };
    });
  } finally { isLoading.value = false; }
});
</script>

<template>
  <div class="app-page">
    <header class="page-header">
      <div><span class="page-kicker"><Microscope :size="15" /> Monitoramento universal</span><h1 class="page-title">Scouting</h1><p class="page-description">Sessões de campo para plantas daninhas, insetos, doenças, ácaros e nematoides.</p></div>
      <button class="button button-primary" type="button" @click="router.push('/app/scouting/new')"><Plus :size="18" /> Nova sessão</button>
    </header>
    <LoadingPanel v-if="isLoading" class="card" :rows="4" />
    <EmptyState v-else-if="!rows.length" class="card" title="Nenhuma sessão de scouting" description="Inicie um monitoramento em um ciclo agrícola ativo." action-label="Nova sessão" @action="router.push('/app/scouting/new')" />
    <div v-else class="session-grid">
      <button v-for="row in rows" :key="row.id" class="session-card card" type="button" @click="router.push(`/app/scouting/sessions/${row.id}`)">
        <div class="session-head"><span class="session-icon"><Microscope :size="20" /></span><StatusBadge :status="row.status" /></div>
        <strong>{{ row.field?.name ?? 'Talhão' }}</strong>
        <span>{{ row.cycle?.season_code ?? 'Safra' }} · {{ formatDateTime(row.started_at) }}</span>
        <div class="session-metrics"><div><small>Observações</small><b>{{ row.observation_count }}</b></div><div><small>Detecções</small><b>{{ row.detected_count }}</b></div></div>
      </button>
    </div>
  </div>
</template>

<style scoped>
.session-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; }
.session-card { display: grid; min-height: 210px; align-content: start; gap: 9px; padding: 19px; cursor: pointer; text-align: left; transition: 150ms ease; }
.session-card:hover { transform: translateY(-2px); border-color: var(--green-300); box-shadow: var(--shadow-md); }
.session-head { display: flex; align-items: center; justify-content: space-between; margin-bottom: 7px; }
.session-icon { display: grid; width: 42px; height: 42px; place-items: center; border-radius: 13px; color: var(--green-800); background: var(--green-100); }
.session-card > strong { font-size: .95rem; }
.session-card > span { color: var(--ink-500); font-size: .75rem; }
.session-metrics { display: grid; grid-template-columns: 1fr 1fr; gap: 9px; margin-top: auto; }
.session-metrics div { display: grid; gap: 3px; padding: 10px; border-radius: 10px; background: var(--surface-muted); }
.session-metrics small { color: var(--ink-500); font-size: .66rem; }
.session-metrics b { font-size: 1rem; }
@media (max-width: 950px) { .session-grid { grid-template-columns: repeat(2, 1fr); } }
@media (max-width: 620px) { .session-grid { grid-template-columns: 1fr; } }
</style>
