<script setup lang="ts">
import { computed } from 'vue';
import { Compass, MapPin } from '@lucide/vue';

import type { GeoJsonGeometry } from '@/types/domain';
import { geometryToEditorPoints } from '@/utils/geo';

const props = withDefaults(
  defineProps<{
    geometry?: GeoJsonGeometry | null;
    height?: number;
    label?: string;
  }>(),
  { geometry: null, height: 210, label: 'Limite do talhão' },
);

const points = computed(() => geometryToEditorPoints(props.geometry));
const polygon = computed(() => points.value.map((point) => `${point.x},${point.y}`).join(' '));
</script>

<template>
  <div class="boundary-preview" :style="{ minHeight: `${height}px` }">
    <svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true">
      <defs>
        <pattern id="grid" width="10" height="10" patternUnits="userSpaceOnUse">
          <path d="M 10 0 L 0 0 0 10" fill="none" stroke="currentColor" stroke-width=".35" />
        </pattern>
        <linearGradient id="fieldFill" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="#4f9d80" stop-opacity=".9" />
          <stop offset="1" stop-color="#23624f" stop-opacity=".78" />
        </linearGradient>
      </defs>
      <rect width="100" height="100" fill="url(#grid)" class="grid-layer" />
      <path d="M8 78 C28 65 39 76 57 63 S83 56 94 41" class="terrain-line" />
      <path d="M4 30 C22 18 41 28 58 17 S83 9 97 14" class="terrain-line terrain-light" />
      <polygon v-if="polygon" :points="polygon" fill="url(#fieldFill)" class="field-shape" />
      <circle v-for="(point, index) in points" :key="index" :cx="point.x" :cy="point.y" r="1.5" class="field-node" />
    </svg>
    <div v-if="!points.length" class="boundary-empty">
      <MapPin :size="25" />
      <span>Sem polígono cadastrado</span>
    </div>
    <div class="boundary-caption">
      <span><MapPin :size="14" /> {{ label }}</span>
      <span><Compass :size="14" /> WGS 84</span>
    </div>
  </div>
</template>

<style scoped>
.boundary-preview {
  position: relative;
  overflow: hidden;
  border: 1px solid var(--line);
  border-radius: 16px;
  color: rgb(29 81 65 / 10%);
  background:
    radial-gradient(circle at 20% 20%, rgb(137 189 169 / 38%), transparent 18rem),
    linear-gradient(145deg, #edf5f1, #e7f0ec);
}
.boundary-preview > svg { position: absolute; inset: 0; width: 100%; height: 100%; }
.grid-layer { color: rgb(37 88 72 / 12%); }
.terrain-line { fill: none; stroke: rgb(36 101 83 / 15%); stroke-width: 1; }
.terrain-light { stroke: rgb(255 255 255 / 55%); }
.field-shape { stroke: #174f3f; stroke-width: 1.1; vector-effect: non-scaling-stroke; filter: drop-shadow(0 8px 10px rgb(18 58 48 / 20%)); }
.field-node { fill: #fff; stroke: #174f3f; stroke-width: .65; vector-effect: non-scaling-stroke; }
.boundary-empty {
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
  align-content: center;
  gap: 8px;
  color: var(--ink-500);
  font-size: .82rem;
}
.boundary-caption {
  position: absolute;
  right: 10px;
  bottom: 10px;
  left: 10px;
  display: flex;
  justify-content: space-between;
  gap: 10px;
}
.boundary-caption span {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  padding: 6px 8px;
  border-radius: 9px;
  color: var(--green-800);
  background: rgb(255 255 255 / 82%);
  box-shadow: var(--shadow-sm);
  font-size: .68rem;
  font-weight: 750;
  backdrop-filter: blur(8px);
}
</style>
