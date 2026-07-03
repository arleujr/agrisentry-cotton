<script setup lang="ts">
import { AlertTriangle, CheckCircle2, CircleAlert, Info, MoveRight } from '@lucide/vue';
import { useRouter } from 'vue-router';

import type { DashboardAlert } from '@/types/domain';

const props = defineProps<{ alerts: DashboardAlert[] }>();
const router = useRouter();
const icons = { critical: CircleAlert, warning: AlertTriangle, info: Info, success: CheckCircle2 };
</script>

<template>
  <div class="alert-list">
    <article v-for="alert in alerts" :key="alert.id" class="alert-item" :class="`alert-${alert.severity}`">
      <span class="alert-icon"><component :is="icons[alert.severity]" :size="19" /></span>
      <div>
        <strong>{{ alert.title }}</strong>
        <p>{{ alert.description }}</p>
      </div>
      <button v-if="alert.to" type="button" @click="router.push(alert.to)">
        {{ alert.actionLabel ?? 'Ver' }} <MoveRight :size="15" />
      </button>
    </article>
  </div>
</template>

<style scoped>
.alert-list { display: grid; gap: 10px; }
.alert-item {
  display: grid;
  grid-template-columns: auto 1fr auto;
  align-items: center;
  gap: 12px;
  padding: 13px 14px;
  border: 1px solid var(--line);
  border-radius: 13px;
  background: var(--surface-muted);
}
.alert-icon { display: grid; width: 36px; height: 36px; place-items: center; border-radius: 11px; }
.alert-critical .alert-icon { color: var(--red-600); background: var(--red-100); }
.alert-warning .alert-icon { color: #8b5a13; background: var(--amber-100); }
.alert-info .alert-icon { color: var(--blue-600); background: var(--blue-100); }
.alert-success .alert-icon { color: var(--green-700); background: var(--green-100); }
.alert-item strong { display: block; margin-bottom: 3px; font-size: .82rem; }
.alert-item p { margin: 0; color: var(--ink-500); font-size: .74rem; line-height: 1.4; }
.alert-item button { display: inline-flex; align-items: center; gap: 5px; padding: 7px 9px; border-radius: 9px; cursor: pointer; color: var(--green-700); background: transparent; font-size: .72rem; font-weight: 780; }
.alert-item button:hover { background: var(--green-100); }
@media (max-width: 620px) {
  .alert-item { grid-template-columns: auto 1fr; }
  .alert-item button { grid-column: 2; justify-self: start; }
}
</style>
