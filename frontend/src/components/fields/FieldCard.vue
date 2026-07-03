<script setup lang="ts">
import { ArrowRight, CalendarDays, Layers3, MapPinned } from '@lucide/vue';
import { useRouter } from 'vue-router';

import StatusBadge from '@/components/common/StatusBadge.vue';
import type { FieldResponse } from '@/types/domain';
import { formatArea } from '@/utils/format';

const props = defineProps<{ field: FieldResponse }>();
const router = useRouter();
</script>

<template>
  <article class="field-card card" @click="router.push(`/app/fields/${field.id}`)">
    <div class="field-visual">
      <svg viewBox="0 0 160 100" preserveAspectRatio="none" aria-hidden="true">
        <defs>
          <linearGradient :id="`field-gradient-${field.id}`" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" stop-color="#65aa8f" />
            <stop offset="1" stop-color="#256650" />
          </linearGradient>
        </defs>
        <path d="M0 74 C29 52 50 72 82 50 S127 27 160 36V100H0Z" fill="rgba(255,255,255,.12)" />
        <path d="M10 76L30 22 91 13 148 42 132 86 52 91Z" :fill="`url(#field-gradient-${field.id})`" stroke="rgba(255,255,255,.85)" stroke-width="2" />
        <path d="M21 69 41 31M43 83 60 22M71 84 87 22M101 79 113 31M124 76 132 43" stroke="rgba(255,255,255,.20)" stroke-width="1" />
      </svg>
      <span class="field-code"><MapPinned :size="14" /> {{ field.external_code ?? 'Sem código' }}</span>
    </div>
    <div class="field-content">
      <div class="field-title-row">
        <div>
          <h3>{{ field.name }}</h3>
          <p>{{ formatArea(field.calculated_area_ha ?? field.declared_area_ha) }}</p>
        </div>
        <StatusBadge :status="field.current_cycle_status ?? field.registration_status" />
      </div>
      <div class="field-meta">
        <span><CalendarDays :size="15" /> {{ field.current_season_code ?? 'Sem ciclo ativo' }}</span>
        <span><Layers3 :size="15" /> {{ field.current_technology_stack_id ? 'Biotecnologia validada' : 'Convencional / a definir' }}</span>
      </div>
      <button class="field-link" type="button">
        Abrir painel do talhão <ArrowRight :size="16" />
      </button>
    </div>
  </article>
</template>

<style scoped>
.field-card { overflow: hidden; cursor: pointer; transition: 180ms ease; }
.field-card:hover { transform: translateY(-3px); border-color: var(--green-300); box-shadow: var(--shadow-md); }
.field-visual { position: relative; height: 132px; overflow: hidden; background: linear-gradient(145deg, #23614e, #143c31); }
.field-visual svg { width: 100%; height: 100%; }
.field-code {
  position: absolute;
  top: 12px;
  left: 12px;
  display: inline-flex;
  align-items: center;
  gap: 5px;
  padding: 6px 8px;
  border-radius: 9px;
  color: #fff;
  background: rgb(8 37 29 / 48%);
  font-size: .68rem;
  font-weight: 750;
  backdrop-filter: blur(8px);
}
.field-content { padding: 18px; }
.field-title-row { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; }
h3 { margin-bottom: 4px; font-size: 1.02rem; }
.field-title-row p { margin-bottom: 0; color: var(--ink-500); font-size: .78rem; }
.field-meta { display: grid; gap: 7px; margin: 16px 0; color: var(--ink-700); font-size: .77rem; }
.field-meta span { display: flex; align-items: center; gap: 7px; }
.field-link { display: flex; align-items: center; gap: 7px; padding: 0; cursor: pointer; color: var(--green-700); background: transparent; font-size: .78rem; font-weight: 800; }
</style>
