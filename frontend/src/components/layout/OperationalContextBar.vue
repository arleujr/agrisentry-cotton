<script setup lang="ts">
import {
  Building2,
  CalendarDays,
  MapPinned,
  RefreshCw,
  Sprout,
} from '@lucide/vue';

import { useAuthStore } from '@/stores/auth';
import { useOperationalContextStore } from '@/stores/operational-context';

const auth = useAuthStore();
const context = useOperationalContextStore();

function onFieldChange(event: Event): void {
  const target = event.target as HTMLSelectElement;
  context.selectField(target.value || null);
}

function onCropCycleChange(event: Event): void {
  const target = event.target as HTMLSelectElement;
  context.selectCropCycle(target.value || null);
}

function refresh(): void {
  void context.load(true);
}
</script>

<template>
  <section class="context-bar" aria-label="Contexto operacional atual">
    <div class="context-identity">
      <span class="context-icon context-icon-organization"><Building2 :size="17" /></span>
      <div>
        <small>Organização</small>
        <strong>AgriSentry Demo</strong>
      </div>
    </div>

    <div class="context-divider" />

    <label class="context-select">
      <span><MapPinned :size="15" /> Talhão</span>
      <select
        :value="context.selectedFieldId ?? ''"
        :disabled="context.isLoading || context.fields.length === 0"
        @change="onFieldChange"
      >
        <option value="">Selecione um talhão</option>
        <option v-for="field in context.fields" :key="field.id" :value="field.id">
          {{ field.name }}
        </option>
      </select>
    </label>

    <label class="context-select context-select-cycle">
      <span><Sprout :size="15" /> Ciclo agrícola</span>
      <select
        :value="context.selectedCropCycleId ?? ''"
        :disabled="context.isLoading || context.availableCropCycles.length === 0"
        @change="onCropCycleChange"
      >
        <option value="">Selecione um ciclo</option>
        <option
          v-for="cycle in context.availableCropCycles"
          :key="cycle.id"
          :value="cycle.id"
        >
          {{ cycle.season_code }} · {{ cycle.status }}
        </option>
      </select>
    </label>

    <div class="context-season">
      <span><CalendarDays :size="15" /> Safra</span>
      <strong>{{ context.seasonCode ?? 'Sem ciclo selecionado' }}</strong>
    </div>

    <div class="context-spacer" />

    <div v-if="context.error" class="context-error" role="status">
      Falha ao carregar contexto
    </div>

    <button
      class="context-refresh"
      type="button"
      :disabled="context.isLoading"
      title="Atualizar contexto operacional"
      aria-label="Atualizar contexto operacional"
      @click="refresh"
    >
      <RefreshCw :size="17" :class="{ spinning: context.isLoading }" />
    </button>

    <span class="context-user" :title="auth.organizationId ?? undefined">
      {{ auth.initials }}
    </span>
  </section>
</template>

<style scoped>
.context-bar {
  position: sticky;
  z-index: 180;
  top: var(--topbar-height);
  display: flex;
  min-height: var(--contextbar-height);
  align-items: center;
  gap: 14px;
  padding: 10px 30px;
  border-bottom: 1px solid rgb(219 229 225 / 90%);
  background: rgb(255 255 255 / 94%);
  box-shadow: 0 8px 28px rgb(11 42 34 / 4%);
  backdrop-filter: blur(16px);
}

.context-identity,
.context-season {
  display: flex;
  min-width: 0;
  align-items: center;
  gap: 10px;
}

.context-identity > div,
.context-season {
  min-width: 0;
}

.context-identity small,
.context-season span,
.context-select > span {
  display: flex;
  align-items: center;
  gap: 5px;
  margin-bottom: 3px;
  color: var(--ink-500);
  font-size: .66rem;
  font-weight: 800;
  letter-spacing: .05em;
  text-transform: uppercase;
}

.context-identity strong,
.context-season strong {
  display: block;
  overflow: hidden;
  max-width: 170px;
  font-size: .82rem;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.context-icon {
  display: grid;
  width: 34px;
  height: 34px;
  flex: 0 0 auto;
  place-items: center;
  border-radius: 11px;
}

.context-icon-organization {
  color: var(--green-800);
  background: var(--green-100);
}

.context-divider {
  width: 1px;
  height: 34px;
  background: var(--line);
}

.context-select {
  display: grid;
  min-width: 170px;
  gap: 1px;
}

.context-select-cycle {
  min-width: 220px;
}

.context-select select {
  width: 100%;
  min-height: 30px;
  padding: 0 26px 0 0;
  border: 0;
  outline: 0;
  color: var(--ink-900);
  background: transparent;
  font-size: .82rem;
  font-weight: 750;
  cursor: pointer;
}

.context-select select:disabled {
  cursor: wait;
  color: var(--ink-500);
}

.context-spacer {
  flex: 1 1 auto;
}

.context-error {
  color: var(--red-600);
  font-size: .73rem;
  font-weight: 750;
}

.context-refresh {
  display: grid;
  width: 36px;
  height: 36px;
  flex: 0 0 auto;
  place-items: center;
  border: 1px solid var(--line);
  border-radius: 11px;
  color: var(--ink-700);
  background: var(--surface);
  cursor: pointer;
}

.context-refresh:hover:not(:disabled) {
  color: var(--green-800);
  border-color: var(--green-300);
  background: var(--green-50);
}

.context-refresh:disabled {
  cursor: wait;
  opacity: .6;
}

.context-user {
  display: none;
  width: 34px;
  height: 34px;
  flex: 0 0 auto;
  place-items: center;
  border-radius: 11px;
  color: #fff;
  background: var(--green-700);
  font-size: .7rem;
  font-weight: 850;
}

.spinning {
  animation: spin 800ms linear infinite;
}

@keyframes spin {
  to { transform: rotate(360deg); }
}

@media (max-width: 1180px) {
  .context-identity,
  .context-divider {
    display: none;
  }

  .context-bar {
    overflow-x: auto;
  }

  .context-select,
  .context-select-cycle {
    min-width: 190px;
  }
}

@media (max-width: 980px) {
  .context-bar {
    top: var(--topbar-height);
    padding-inline: 18px;
  }

  .context-user {
    display: grid;
  }
}

@media (max-width: 680px) {
  .context-bar {
    top: var(--topbar-height);
    gap: 12px;
    padding: 9px 14px;
  }

  .context-season,
  .context-error,
  .context-user {
    display: none;
  }

  .context-select,
  .context-select-cycle {
    min-width: 170px;
  }
}
</style>
