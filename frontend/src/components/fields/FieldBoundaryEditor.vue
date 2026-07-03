<script setup lang="ts">
import { computed, ref, watch } from 'vue';
import { RotateCcw, Trash2 } from '@lucide/vue';

import type { GeoJsonGeometry } from '@/types/domain';
import { editorPointsToPolygon, geometryToEditorPoints, type EditorPoint } from '@/utils/geo';

const props = withDefaults(defineProps<{ modelValue?: GeoJsonGeometry | null }>(), { modelValue: null });
const emit = defineEmits<{ 'update:modelValue': [value: GeoJsonGeometry | null] }>();

const canvas = ref<SVGSVGElement | null>(null);
const points = ref<EditorPoint[]>(geometryToEditorPoints(props.modelValue));
const polygon = computed(() => points.value.map((point) => `${point.x},${point.y}`).join(' '));

watch(
  () => props.modelValue,
  (value) => {
    const incoming = geometryToEditorPoints(value);
    if (incoming.length && !points.value.length) points.value = incoming;
  },
);

watch(
  points,
  (value) => emit('update:modelValue', editorPointsToPolygon(value)),
  { deep: true },
);

function addPoint(event: MouseEvent): void {
  const element = canvas.value;
  if (!element) return;
  const rect = element.getBoundingClientRect();
  const x = ((event.clientX - rect.left) / rect.width) * 100;
  const y = ((event.clientY - rect.top) / rect.height) * 100;
  points.value.push({ x: Math.max(3, Math.min(97, x)), y: Math.max(3, Math.min(97, y)) });
}

function removeLast(): void {
  points.value.pop();
}

function clear(): void {
  points.value = [];
}

function resetDemo(): void {
  points.value = [
    { x: 17, y: 72 },
    { x: 23, y: 28 },
    { x: 59, y: 18 },
    { x: 85, y: 39 },
    { x: 72, y: 78 },
    { x: 39, y: 88 },
  ];
}
</script>

<template>
  <div class="boundary-editor">
    <div class="editor-toolbar">
      <div>
        <strong>Desenhe o polígono</strong>
        <span>Clique no plano para adicionar vértices. Mínimo de três pontos.</span>
      </div>
      <div class="editor-actions">
        <button class="button button-ghost button-icon" type="button" title="Remover último ponto" :disabled="!points.length" @click="removeLast">
          <Trash2 :size="18" />
        </button>
        <button class="button button-ghost button-icon" type="button" title="Limpar" :disabled="!points.length" @click="clear">
          <RotateCcw :size="18" />
        </button>
        <button class="button button-secondary" type="button" @click="resetDemo">Polígono demo</button>
      </div>
    </div>
    <svg ref="canvas" class="editor-canvas" viewBox="0 0 100 100" preserveAspectRatio="none" @click="addPoint">
      <defs>
        <pattern id="editor-grid" width="5" height="5" patternUnits="userSpaceOnUse">
          <path d="M 5 0 L 0 0 0 5" fill="none" stroke="currentColor" stroke-width=".22" />
        </pattern>
      </defs>
      <rect width="100" height="100" fill="url(#editor-grid)" class="grid-bg" />
      <polyline v-if="points.length" :points="polygon" class="path-line" />
      <polygon v-if="points.length >= 3" :points="polygon" class="polygon-fill" />
      <circle v-for="(point, index) in points" :key="index" :cx="point.x" :cy="point.y" r="1.8" class="point-node" />
    </svg>
    <div class="editor-status">
      <span>{{ points.length }} vértices</span>
      <span :class="{ ready: points.length >= 3 }">{{ points.length >= 3 ? 'Polígono válido' : 'Adicione mais pontos' }}</span>
    </div>
  </div>
</template>

<style scoped>
.boundary-editor { display: grid; gap: 12px; }
.editor-toolbar { display: flex; align-items: center; justify-content: space-between; gap: 14px; }
.editor-toolbar > div:first-child { display: grid; gap: 3px; }
.editor-toolbar strong { font-size: .88rem; }
.editor-toolbar span { color: var(--ink-500); font-size: .76rem; }
.editor-actions { display: flex; align-items: center; gap: 6px; }
.editor-canvas {
  width: 100%;
  height: 320px;
  border: 1px solid var(--line);
  border-radius: 16px;
  cursor: crosshair;
  color: rgb(34 93 73 / 16%);
  background: linear-gradient(145deg, #eff6f2, #e3eee9);
}
.grid-bg { color: rgb(34 93 73 / 13%); }
.path-line { fill: none; stroke: #1f604c; stroke-width: 1; stroke-dasharray: 2 1; vector-effect: non-scaling-stroke; }
.polygon-fill { fill: rgb(47 125 101 / 38%); stroke: #164b3b; stroke-width: 1.1; vector-effect: non-scaling-stroke; }
.point-node { fill: #fff; stroke: #164b3b; stroke-width: .7; vector-effect: non-scaling-stroke; }
.editor-status { display: flex; justify-content: space-between; color: var(--ink-500); font-size: .76rem; }
.editor-status .ready { color: var(--green-700); font-weight: 780; }
@media (max-width: 680px) {
  .editor-toolbar { align-items: flex-start; flex-direction: column; }
  .editor-canvas { height: 260px; }
}
</style>
