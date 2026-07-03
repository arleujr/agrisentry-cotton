<script setup lang="ts">
import { computed } from 'vue';
import { ArrowRight, CalendarDays, Sprout } from '@lucide/vue';

import StatusBadge from '@/components/common/StatusBadge.vue';
import type { CropCycleResponse, UUID } from '@/types/domain';
import { formatDate } from '@/utils/format';

const props = withDefaults(
  defineProps<{
    cycles: CropCycleResponse[];
    selectedCycleId?: UUID | null;
  }>(),
  { selectedCycleId: null },
);

const emit = defineEmits<{
  open: [cycleId: UUID];
}>();

const orderedCycles = computed(() =>
  [...props.cycles].sort((left, right) => {
    const leftPriority = left.status === 'ACTIVE' ? 0 : left.status === 'PLANNED' ? 1 : 2;
    const rightPriority = right.status === 'ACTIVE' ? 0 : right.status === 'PLANNED' ? 1 : 2;

    if (leftPriority !== rightPriority) return leftPriority - rightPriority;

    const leftDate = left.planting_date ? new Date(left.planting_date).getTime() : 0;
    const rightDate = right.planting_date ? new Date(right.planting_date).getTime() : 0;
    return rightDate - leftDate;
  }),
);
</script>

<template>
  <ol class="cycle-timeline" aria-label="Histórico de ciclos agrícolas">
    <li
      v-for="cycle in orderedCycles"
      :key="cycle.id"
      :class="{ selected: cycle.id === selectedCycleId }"
    >
      <span class="timeline-marker"><Sprout :size="17" /></span>
      <button type="button" @click="emit('open', cycle.id)">
        <span class="cycle-copy">
          <span class="cycle-heading">
            <strong>{{ cycle.season_code }}</strong>
            <StatusBadge :status="cycle.status" />
          </span>
          <small>
            <CalendarDays :size="13" />
            Plantio {{ formatDate(cycle.planting_date) }}
            <template v-if="cycle.dae !== null && cycle.dae !== undefined"> · {{ cycle.dae }} DAE</template>
          </small>
        </span>
        <ArrowRight :size="17" />
      </button>
    </li>
  </ol>
</template>

<style scoped>
.cycle-timeline {
  display: grid;
  gap: 0;
  margin: 0;
  padding: 0;
  list-style: none;
}
.cycle-timeline li {
  position: relative;
  display: grid;
  grid-template-columns: 34px minmax(0, 1fr);
  gap: 10px;
  min-width: 0;
}
.cycle-timeline li:not(:last-child)::after {
  position: absolute;
  top: 34px;
  bottom: 0;
  left: 16px;
  width: 1px;
  content: '';
  background: var(--line);
}
.timeline-marker {
  position: relative;
  z-index: 1;
  display: grid;
  width: 34px;
  height: 34px;
  place-items: center;
  border: 1px solid var(--line);
  border-radius: 11px;
  color: var(--ink-500);
  background: var(--surface);
}
.selected .timeline-marker {
  color: var(--green-800);
  border-color: var(--green-300);
  background: var(--green-100);
}
.cycle-timeline button {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  align-items: center;
  gap: 12px;
  width: 100%;
  margin-bottom: 10px;
  padding: 11px 12px;
  border: 1px solid transparent;
  border-radius: 12px;
  cursor: pointer;
  color: var(--ink-900);
  background: transparent;
  text-align: left;
  transition: 150ms ease;
}
.cycle-timeline button:hover,
.selected button {
  border-color: var(--green-200);
  background: var(--green-50);
}
.cycle-heading {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
  margin-bottom: 5px;
}
.cycle-heading strong { font-size: .82rem; }
.cycle-copy { min-width: 0; }
.cycle-copy small {
  display: flex;
  align-items: center;
  gap: 5px;
  color: var(--ink-500);
  font-size: .69rem;
  line-height: 1.4;
}
.cycle-timeline button > svg { color: var(--ink-300); }
</style>
