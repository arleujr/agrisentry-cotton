<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { CalendarDays, Plus, Sprout } from '@lucide/vue';
import { useRouter } from 'vue-router';

import EmptyState from '@/components/common/EmptyState.vue';
import LoadingPanel from '@/components/common/LoadingPanel.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import type { CropCycleResponse, FieldResponse } from '@/types/domain';
import { formatDate } from '@/utils/format';

const router = useRouter();
const catalog = useCatalogStore();
const cycles = ref<CropCycleResponse[]>([]);
const fields = ref<FieldResponse[]>([]);
const statusFilter = ref('');
const isLoading = ref(true);

const filtered = computed(() => cycles.value.filter((cycle) => !statusFilter.value || cycle.status === statusFilter.value));
function fieldName(id: string): string { return fields.value.find((field) => field.id === id)?.name ?? 'Talhão'; }

onMounted(async () => {
  try {
    [cycles.value, fields.value] = await Promise.all([api.listCropCycles(), api.listFields()]);
    await catalog.load(cycles.value[0]?.crop_id);
  } finally { isLoading.value = false; }
});
</script>

<template>
  <div class="app-page">
    <header class="page-header">
      <div><span class="page-kicker"><Sprout :size="15" /> Safras e genética</span><h1 class="page-title">Ciclos agrícolas</h1><p class="page-description">Cultivar, technology stack, plantio, emergência e estágio por safra.</p></div>
      <button class="button button-primary" type="button" @click="router.push('/app/crop-cycles/new')"><Plus :size="18" /> Novo ciclo</button>
    </header>
    <div class="filter-bar card">
      <select v-model="statusFilter" class="select"><option value="">Todos os status</option><option>ACTIVE</option><option>PLANNED</option><option>DRAFT</option><option>HARVESTED</option></select>
      <span>{{ filtered.length }} ciclos</span>
    </div>
    <LoadingPanel v-if="isLoading" class="card" :rows="4" />
    <EmptyState v-else-if="!filtered.length" class="card" title="Nenhum ciclo agrícola" description="Crie uma safra e vincule cultivar e tecnologia." action-label="Criar ciclo" @action="router.push('/app/crop-cycles/new')" />
    <div v-else class="cycle-list">
      <button v-for="cycle in filtered" :key="cycle.id" class="cycle-row card" type="button" @click="router.push(`/app/crop-cycles/${cycle.id}`)">
        <span class="cycle-icon"><CalendarDays :size="20" /></span>
        <div class="cycle-main"><strong>{{ cycle.season_code }}</strong><span>{{ fieldName(cycle.field_id) }}</span></div>
        <div class="cycle-meta"><span>Cultivar</span><strong>{{ catalog.cultivarName(cycle.cultivar_id) }}</strong></div>
        <div class="cycle-meta"><span>Plantio</span><strong>{{ formatDate(cycle.planting_date) }}</strong></div>
        <div class="cycle-meta"><span>DAE</span><strong>{{ cycle.dae ?? '—' }}</strong></div>
        <StatusBadge :status="cycle.status" />
      </button>
    </div>
  </div>
</template>

<style scoped>
.filter-bar { display: flex; align-items: center; justify-content: space-between; gap: 15px; margin-bottom: 18px; padding: 13px; }
.filter-bar .select { width: 220px; }
.filter-bar span { color: var(--ink-500); font-size: .78rem; }
.cycle-list { display: grid; gap: 11px; }
.cycle-row { display: grid; grid-template-columns: auto minmax(180px, 1fr) repeat(3, minmax(110px, .5fr)) auto; align-items: center; gap: 16px; padding: 16px; cursor: pointer; text-align: left; transition: 150ms ease; }
.cycle-row:hover { transform: translateY(-1px); border-color: var(--green-300); box-shadow: var(--shadow-md); }
.cycle-icon { display: grid; width: 42px; height: 42px; place-items: center; border-radius: 13px; color: var(--green-800); background: var(--green-100); }
.cycle-main, .cycle-meta { display: grid; gap: 4px; }
.cycle-main strong { font-size: .92rem; }
.cycle-main span, .cycle-meta span { color: var(--ink-500); font-size: .7rem; }
.cycle-meta strong { overflow: hidden; font-size: .77rem; text-overflow: ellipsis; white-space: nowrap; }
@media (max-width: 950px) { .cycle-row { grid-template-columns: auto 1fr auto; } .cycle-meta { display: none; } }
</style>
