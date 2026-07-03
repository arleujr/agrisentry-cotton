<script setup lang="ts">
import { computed } from 'vue';

const props = withDefaults(
  defineProps<{
    status: string | null | undefined;
    label?: string;
  }>(),
  { label: undefined },
);

const normalized = computed(() => (props.status ?? 'UNKNOWN').toUpperCase());
const tone = computed(() => {
  if (['ACTIVE', 'COMPLETED', 'ELIGIBLE', 'COMPLIANT', 'PASSED', 'VERIFIED', 'PUBLISHED'].includes(normalized.value)) {
    return 'success';
  }
  if (['FAILED', 'BLOCKED', 'NON_COMPLIANT', 'CRITICAL', 'PROHIBITED', 'CANCELED'].includes(normalized.value)) {
    return 'danger';
  }
  if (['WARNING', 'QUEUED', 'RUNNING', 'PLANNED', 'DRAFT', 'IN_PROGRESS', 'ELIGIBLE_WITH_CONDITIONS'].includes(normalized.value)) {
    return 'warning';
  }
  return 'info';
});

const display = computed(() => props.label ?? normalized.value.replaceAll('_', ' '));
</script>

<template>
  <span class="badge" :class="`badge-${tone}`">{{ display }}</span>
</template>
