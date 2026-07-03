<script setup lang="ts">
import { computed, ref } from 'vue';
import {
  ArrowUpRight,
  Layers3,
  MapPinned,
  ScanSearch,
} from '@lucide/vue';

import type {
  FieldResponse,
  GeoJsonGeometry,
  ScoutingObservationResponse,
  UUID,
} from '@/types/domain';
import { formatArea } from '@/utils/format';

const props = withDefaults(
  defineProps<{
    fields: FieldResponse[];
    observations?: ScoutingObservationResponse[];
    targetNames?: Record<UUID, string>;
    selectedFieldId?: UUID | null;
    detectedCount?: number;
  }>(),
  {
    observations: () => [],
    targetNames: () => ({}),
    selectedFieldId: null,
    detectedCount: 0,
  },
);

const emit = defineEmits<{
  select: [fieldId: UUID];
  open: [fieldId: UUID];
}>();

type Position = [number, number];

interface Bounds {
  minLongitude: number;
  maxLongitude: number;
  minLatitude: number;
  maxLatitude: number;
  longitudeSpan: number;
  latitudeSpan: number;
}

interface MapFeature {
  key: string;
  field: FieldResponse;
  points: string;
  centerX: number;
  centerY: number;
}

interface ObservationSource {
  observation: ScoutingObservationResponse;
  position: Position;
}

interface ObservationFeature extends ObservationSource {
  x: number;
  y: number;
  tone: 'detected' | 'clear' | 'resolved' | 'unknown';
  label: string;
}

const VIEWBOX_WIDTH = 1000;
const VIEWBOX_HEIGHT = 560;
const MAP_PADDING = 76;

const showFields = ref(true);
const showScouting = ref(true);

function isPosition(value: unknown): value is Position {
  return (
    Array.isArray(value) &&
    value.length >= 2 &&
    typeof value[0] === 'number' &&
    Number.isFinite(value[0]) &&
    typeof value[1] === 'number' &&
    Number.isFinite(value[1])
  );
}

function ringFrom(value: unknown): Position[] {
  if (!Array.isArray(value)) return [];
  return value.filter(isPosition);
}

function geometryRings(geometry: GeoJsonGeometry | null | undefined): Position[][] {
  if (!geometry || !Array.isArray(geometry.coordinates)) return [];

  if (geometry.type === 'Polygon') {
    const outerRing = ringFrom(geometry.coordinates[0]);
    return outerRing.length >= 3 ? [outerRing] : [];
  }

  if (geometry.type === 'MultiPolygon') {
    return geometry.coordinates
      .map((polygon) => {
        if (!Array.isArray(polygon)) return [];
        return ringFrom(polygon[0]);
      })
      .filter((ring) => ring.length >= 3);
  }

  return [];
}

function pointFromGeometry(
  geometry: GeoJsonGeometry | null | undefined,
): Position | null {
  if (!geometry || geometry.type !== 'Point') return null;
  return isPosition(geometry.coordinates) ? geometry.coordinates : null;
}

function observationTone(
  state: string,
): ObservationFeature['tone'] {
  if (state === 'DETECTED') return 'detected';
  if (state === 'NOT_DETECTED') return 'clear';
  if (state === 'RESOLVED') return 'resolved';
  return 'unknown';
}

function observationStateLabel(state: string): string {
  const labels: Record<string, string> = {
    DETECTED: 'detectado',
    NOT_DETECTED: 'não detectado',
    RESOLVED: 'resolvido',
    UNKNOWN: 'não classificado',
  };
  return labels[state] ?? state.toLowerCase();
}

const sourceFeatures = computed(() =>
  props.fields.flatMap((field) =>
    geometryRings(field.boundary_geojson).map((ring, index) => ({
      key: `${field.id}-${index}`,
      field,
      ring,
    })),
  ),
);

const observationSources = computed<ObservationSource[]>(() =>
  props.observations.flatMap((observation) => {
    const position = pointFromGeometry(observation.point_geojson);
    return position ? [{ observation, position }] : [];
  }),
);

const mapPositions = computed<Position[]>(() => [
  ...sourceFeatures.value.flatMap((feature) => feature.ring),
  ...observationSources.value.map((feature) => feature.position),
]);

const bounds = computed<Bounds | null>(() => {
  if (!mapPositions.value.length) return null;

  const longitudes = mapPositions.value.map((position) => position[0]);
  const latitudes = mapPositions.value.map((position) => position[1]);
  const minLongitude = Math.min(...longitudes);
  const maxLongitude = Math.max(...longitudes);
  const minLatitude = Math.min(...latitudes);
  const maxLatitude = Math.max(...latitudes);

  return {
    minLongitude,
    maxLongitude,
    minLatitude,
    maxLatitude,
    longitudeSpan: maxLongitude - minLongitude || 1,
    latitudeSpan: maxLatitude - minLatitude || 1,
  };
});

function project([longitude, latitude]: Position): { x: number; y: number } {
  const currentBounds = bounds.value;
  if (!currentBounds) return { x: VIEWBOX_WIDTH / 2, y: VIEWBOX_HEIGHT / 2 };

  return {
    x:
      MAP_PADDING +
      ((longitude - currentBounds.minLongitude) / currentBounds.longitudeSpan) *
        (VIEWBOX_WIDTH - MAP_PADDING * 2),
    y:
      VIEWBOX_HEIGHT -
      MAP_PADDING -
      ((latitude - currentBounds.minLatitude) / currentBounds.latitudeSpan) *
        (VIEWBOX_HEIGHT - MAP_PADDING * 2),
  };
}

const mapFeatures = computed<MapFeature[]>(() =>
  sourceFeatures.value.map((feature) => {
    const normalized = feature.ring.map(project);
    const centerX =
      normalized.reduce((sum, point) => sum + point.x, 0) / normalized.length;
    const centerY =
      normalized.reduce((sum, point) => sum + point.y, 0) / normalized.length;

    return {
      key: feature.key,
      field: feature.field,
      points: normalized.map((point) => `${point.x},${point.y}`).join(' '),
      centerX,
      centerY,
    };
  }),
);

const observationFeatures = computed<ObservationFeature[]>(() =>
  observationSources.value.map((source) => {
    const projected = project(source.position);
    const targetName =
      props.targetNames[source.observation.biological_target_id] ?? 'Alvo monitorado';

    return {
      ...source,
      ...projected,
      tone: observationTone(source.observation.observation_state),
      label: `${targetName} · ${observationStateLabel(source.observation.observation_state)}`,
    };
  }),
);

const selectedField = computed(
  () =>
    props.fields.find((field) => field.id === props.selectedFieldId) ??
    props.fields[0] ??
    null,
);

const mappedFieldCount = computed(
  () => new Set(mapFeatures.value.map((feature) => feature.field.id)).size,
);

function selectField(fieldId: UUID): void {
  emit('select', fieldId);
}

function handleFieldKeydown(event: KeyboardEvent, fieldId: UUID): void {
  if (event.key !== 'Enter' && event.key !== ' ') return;
  event.preventDefault();
  selectField(fieldId);
}
</script>

<template>
  <section class="operations-map card" aria-labelledby="operations-map-title">
    <header class="operations-map-header">
      <div>
        <span class="page-kicker"><MapPinned :size="15" /> Mapa operacional</span>
        <h2 id="operations-map-title">Visão espacial da fazenda</h2>
        <p>Selecione um talhão e acompanhe os registros georreferenciados do scouting.</p>
      </div>
      <div class="map-summary" aria-label="Resumo do mapa">
        <span><Layers3 :size="15" /> {{ mappedFieldCount }} talhões mapeados</span>
        <span><ScanSearch :size="15" /> {{ detectedCount }} detecções recentes</span>
      </div>
    </header>

    <div class="map-canvas">
      <svg
        v-if="mapPositions.length"
        viewBox="0 0 1000 560"
        preserveAspectRatio="xMidYMid meet"
        role="img"
        aria-label="Mapa dos talhões e observações de scouting"
      >
        <defs>
          <pattern id="operationsGrid" width="42" height="42" patternUnits="userSpaceOnUse">
            <path d="M 42 0 L 0 0 0 42" class="map-grid-line" />
          </pattern>
          <linearGradient id="mapFieldDefault" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" stop-color="#78b99e" />
            <stop offset="1" stop-color="#367a62" />
          </linearGradient>
          <linearGradient id="mapFieldSelected" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" stop-color="#d8a64c" />
            <stop offset="1" stop-color="#9d6818" />
          </linearGradient>
          <filter id="fieldShadow" x="-30%" y="-30%" width="160%" height="160%">
            <feDropShadow dx="0" dy="10" stdDeviation="10" flood-color="#0b2a22" flood-opacity=".2" />
          </filter>
        </defs>

        <rect width="1000" height="560" class="map-background" />
        <rect width="1000" height="560" fill="url(#operationsGrid)" />
        <path d="M0 424 C174 360 260 455 424 376 S738 308 1000 350" class="terrain-path" />
        <path d="M0 154 C182 84 338 190 520 106 S808 54 1000 126" class="terrain-path terrain-path-soft" />
        <path d="M90 0 C176 136 104 230 216 350 S388 470 424 560" class="water-path" />

        <g v-if="showFields" class="field-layer">
          <g
            v-for="feature in mapFeatures"
            :key="feature.key"
            class="field-feature"
            :class="{ selected: feature.field.id === selectedField?.id }"
            :data-field-id="feature.field.id"
            role="button"
            tabindex="0"
            :aria-label="`Selecionar ${feature.field.name}`"
            @click="selectField(feature.field.id)"
            @keydown="handleFieldKeydown($event, feature.field.id)"
          >
            <polygon
              :points="feature.points"
              :fill="feature.field.id === selectedField?.id ? 'url(#mapFieldSelected)' : 'url(#mapFieldDefault)'"
              class="field-polygon"
              filter="url(#fieldShadow)"
            />
            <circle :cx="feature.centerX" :cy="feature.centerY" r="17" class="field-marker" />
            <circle :cx="feature.centerX" :cy="feature.centerY" r="5" class="field-marker-core" />
            <text :x="feature.centerX" :y="feature.centerY + 36" class="field-label" text-anchor="middle">
              {{ feature.field.external_code ?? feature.field.name }}
            </text>
          </g>
        </g>

        <g v-if="showScouting" class="scouting-layer">
          <g
            v-for="feature in observationFeatures"
            :key="feature.observation.id"
            class="scouting-marker"
            :class="`marker-${feature.tone}`"
            :data-observation-id="feature.observation.id"
            role="img"
            :aria-label="feature.label"
          >
            <title>{{ feature.label }}</title>
            <circle
              v-if="feature.tone === 'detected'"
              :cx="feature.x"
              :cy="feature.y"
              r="25"
              class="marker-pulse"
            />
            <circle :cx="feature.x" :cy="feature.y" r="15" class="marker-halo" />
            <circle :cx="feature.x" :cy="feature.y" r="7" class="marker-core" />
          </g>
        </g>
      </svg>

      <div v-else class="map-empty">
        <MapPinned :size="30" />
        <strong>Nenhum dado espacial disponível</strong>
        <span>Cadastre um limite de talhão ou uma observação com coordenadas para habilitar o mapa.</span>
      </div>

      <div class="map-toolbar" aria-label="Camadas visíveis">
        <button
          class="map-layer"
          :class="{ active: showFields }"
          type="button"
          data-layer="fields"
          :aria-pressed="showFields"
          @click="showFields = !showFields"
        >
          <Layers3 :size="15" /> Talhões
        </button>
        <button
          class="map-layer"
          :class="{ active: showScouting }"
          type="button"
          data-layer="scouting"
          :aria-pressed="showScouting"
          :disabled="!observationFeatures.length"
          @click="showScouting = !showScouting"
        >
          <ScanSearch :size="15" /> Scouting · {{ observationFeatures.length }}
        </button>
      </div>

      <div class="map-legend" aria-label="Legenda do mapa">
        <template v-if="showFields">
          <span><i class="legend-swatch selected" /> Selecionado</span>
          <span><i class="legend-swatch" /> Outros talhões</span>
        </template>
        <template v-if="showScouting && observationFeatures.length">
          <span><i class="legend-point detected" /> Detectado</span>
          <span><i class="legend-point clear" /> Sem detecção</span>
        </template>
      </div>

      <article v-if="selectedField" class="map-selection">
        <div class="selection-icon"><MapPinned :size="20" /></div>
        <div class="selection-copy">
          <span>Talhão selecionado</span>
          <strong>{{ selectedField.name }}</strong>
          <small>
            {{ formatArea(selectedField.calculated_area_ha ?? selectedField.declared_area_ha) }}
            · {{ selectedField.current_season_code ?? 'Sem safra vinculada' }}
          </small>
        </div>
        <button type="button" aria-label="Abrir painel do talhão" @click="emit('open', selectedField.id)">
          <ArrowUpRight :size="18" />
        </button>
      </article>
    </div>
  </section>
</template>

<style scoped>
.operations-map { overflow: hidden; }
.operations-map-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 18px;
  padding: 22px 24px 18px;
}
.operations-map-header h2 { margin-bottom: 6px; font-size: 1.28rem; }
.operations-map-header p { max-width: 650px; margin-bottom: 0; color: var(--ink-500); font-size: .82rem; line-height: 1.55; }
.map-summary { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: 8px; }
.map-summary span,
.map-layer {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 8px 10px;
  border: 1px solid var(--line);
  border-radius: 999px;
  color: var(--ink-700);
  background: rgb(255 255 255 / 78%);
  font-size: .7rem;
  font-weight: 760;
  backdrop-filter: blur(10px);
}
.map-canvas {
  position: relative;
  min-height: 520px;
  overflow: hidden;
  border-top: 1px solid var(--line);
  background:
    radial-gradient(circle at 74% 18%, rgb(255 255 255 / 70%), transparent 20rem),
    linear-gradient(145deg, #eaf2ee, #dfece7);
}
.map-canvas > svg { position: absolute; inset: 0; width: 100%; height: 100%; }
.map-background { fill: #e8f1ed; }
.map-grid-line { fill: none; stroke: rgb(28 91 71 / 9%); stroke-width: 1; }
.terrain-path { fill: none; stroke: rgb(55 111 91 / 16%); stroke-width: 2.5; stroke-dasharray: 10 8; }
.terrain-path-soft { stroke: rgb(255 255 255 / 75%); stroke-dasharray: 18 12; }
.water-path { fill: none; stroke: rgb(53 111 157 / 24%); stroke-width: 13; stroke-linecap: round; }
.field-feature { cursor: pointer; outline: none; }
.field-polygon { stroke: rgb(255 255 255 / 92%); stroke-width: 4; vector-effect: non-scaling-stroke; transition: 170ms ease; }
.field-feature:hover .field-polygon,
.field-feature:focus-visible .field-polygon { stroke: #123a30; stroke-width: 5; }
.field-feature.selected .field-polygon { stroke: #fff7e6; stroke-width: 6; }
.field-marker { fill: rgb(255 255 255 / 82%); stroke: #174f3f; stroke-width: 2; vector-effect: non-scaling-stroke; }
.field-feature.selected .field-marker { stroke: #8b5a13; }
.field-marker-core { fill: #174f3f; }
.field-feature.selected .field-marker-core { fill: #9d6818; }
.field-label { fill: #173d32; font-size: 15px; font-weight: 850; paint-order: stroke; stroke: rgb(255 255 255 / 90%); stroke-width: 5px; stroke-linejoin: round; }
.scouting-marker { pointer-events: none; }
.marker-pulse { fill: rgb(184 90 42 / 13%); stroke: rgb(184 90 42 / 24%); stroke-width: 2; }
.marker-halo { fill: rgb(255 255 255 / 88%); stroke-width: 3; vector-effect: non-scaling-stroke; }
.marker-core { vector-effect: non-scaling-stroke; }
.marker-detected .marker-halo { stroke: #b85a2a; }
.marker-detected .marker-core { fill: #b85a2a; }
.marker-clear .marker-halo { stroke: #2f8065; }
.marker-clear .marker-core { fill: #2f8065; }
.marker-resolved .marker-halo { stroke: #3d78a5; }
.marker-resolved .marker-core { fill: #3d78a5; }
.marker-unknown .marker-halo { stroke: #697a75; }
.marker-unknown .marker-core { fill: #697a75; }
.map-toolbar { position: absolute; top: 16px; left: 16px; display: flex; flex-wrap: wrap; gap: 7px; }
.map-layer { cursor: pointer; transition: 150ms ease; }
.map-layer:hover:not(:disabled) { border-color: var(--green-300); }
.map-layer.active { color: var(--green-800); border-color: var(--green-200); background: rgb(243 248 246 / 92%); }
.map-layer:disabled { cursor: not-allowed; opacity: .5; }
.map-legend {
  position: absolute;
  top: 16px;
  right: 16px;
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  padding: 9px 11px;
  border: 1px solid rgb(255 255 255 / 80%);
  border-radius: 12px;
  color: var(--ink-700);
  background: rgb(255 255 255 / 82%);
  box-shadow: var(--shadow-sm);
  font-size: .68rem;
  font-weight: 720;
  backdrop-filter: blur(10px);
}
.map-legend span { display: inline-flex; align-items: center; gap: 6px; }
.legend-swatch { width: 12px; height: 12px; border: 2px solid #fff; border-radius: 4px; background: #4e9578; box-shadow: 0 0 0 1px rgb(18 58 48 / 20%); }
.legend-swatch.selected { background: #c58a2c; }
.legend-point { width: 10px; height: 10px; border: 2px solid #fff; border-radius: 999px; box-shadow: 0 0 0 1px rgb(18 58 48 / 20%); }
.legend-point.detected { background: #b85a2a; }
.legend-point.clear { background: #2f8065; }
.map-selection {
  position: absolute;
  right: 18px;
  bottom: 18px;
  left: 18px;
  display: grid;
  grid-template-columns: auto 1fr auto;
  align-items: center;
  gap: 12px;
  max-width: 460px;
  padding: 13px 14px;
  border: 1px solid rgb(255 255 255 / 82%);
  border-radius: 15px;
  background: rgb(255 255 255 / 88%);
  box-shadow: var(--shadow-md);
  backdrop-filter: blur(14px);
}
.selection-icon { display: grid; width: 42px; height: 42px; place-items: center; border-radius: 13px; color: var(--green-800); background: var(--green-100); }
.selection-copy { min-width: 0; }
.selection-copy span { display: block; margin-bottom: 3px; color: var(--green-700); font-size: .63rem; font-weight: 850; letter-spacing: .09em; text-transform: uppercase; }
.selection-copy strong { display: block; overflow: hidden; font-size: .9rem; text-overflow: ellipsis; white-space: nowrap; }
.selection-copy small { display: block; margin-top: 3px; color: var(--ink-500); font-size: .7rem; }
.map-selection button { display: grid; width: 38px; height: 38px; place-items: center; border-radius: 11px; cursor: pointer; color: var(--green-800); background: var(--green-100); }
.map-selection button:hover { background: var(--green-200); }
.map-empty { position: absolute; inset: 0; display: grid; place-items: center; align-content: center; gap: 9px; padding: 30px; color: var(--ink-500); text-align: center; }
.map-empty strong { color: var(--ink-900); }
.map-empty span { max-width: 420px; font-size: .8rem; line-height: 1.5; }
@media (max-width: 760px) {
  .operations-map-header { display: grid; padding: 18px; }
  .map-summary { justify-content: flex-start; }
  .map-canvas { min-height: 430px; }
  .map-legend { top: auto; right: 12px; bottom: 104px; left: 12px; justify-content: center; }
  .map-selection { right: 12px; bottom: 12px; left: 12px; max-width: none; }
  .field-label { font-size: 18px; }
}
</style>
