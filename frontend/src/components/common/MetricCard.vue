<script setup lang="ts">
import type { Component } from 'vue';

withDefaults(
  defineProps<{
    label: string;
    value: string | number;
    description?: string;
    icon: Component;
    tone?: 'green' | 'amber' | 'blue' | 'neutral';
  }>(),
  { description: '', tone: 'green' },
);
</script>

<template>
  <article class="metric-card card" :class="`metric-${tone}`">
    <div class="metric-icon"><component :is="icon" :size="22" /></div>
    <div>
      <span class="metric-label">{{ label }}</span>
      <strong class="metric-value">{{ value }}</strong>
      <p v-if="description" class="metric-description">{{ description }}</p>
    </div>
  </article>
</template>

<style scoped>
.metric-card {
  position: relative;
  display: flex;
  min-height: 135px;
  align-items: flex-start;
  gap: 16px;
  overflow: hidden;
  padding: 20px;
}
.metric-card::after {
  position: absolute;
  top: -35px;
  right: -25px;
  width: 110px;
  height: 110px;
  border-radius: 999px;
  content: '';
  background: currentColor;
  opacity: 0.04;
}
.metric-icon {
  display: grid;
  width: 44px;
  height: 44px;
  flex: 0 0 auto;
  place-items: center;
  border-radius: 14px;
}
.metric-green .metric-icon { color: var(--green-800); background: var(--green-100); }
.metric-amber .metric-icon { color: #8b5a13; background: var(--amber-100); }
.metric-blue .metric-icon { color: var(--blue-600); background: var(--blue-100); }
.metric-neutral .metric-icon { color: var(--ink-700); background: #edf1ef; }
.metric-label {
  display: block;
  margin-bottom: 5px;
  color: var(--ink-500);
  font-size: 0.78rem;
  font-weight: 740;
}
.metric-value {
  display: block;
  font-size: 1.65rem;
  letter-spacing: -0.04em;
}
.metric-description {
  margin: 6px 0 0;
  color: var(--ink-500);
  font-size: 0.78rem;
}
</style>
