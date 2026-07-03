<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { MapPinned, Plus, Search } from '@lucide/vue';
import { useRouter } from 'vue-router';

import EmptyState from '@/components/common/EmptyState.vue';
import LoadingPanel from '@/components/common/LoadingPanel.vue';
import FieldCard from '@/components/fields/FieldCard.vue';
import { api } from '@/services/api';
import type { FieldResponse } from '@/types/domain';

const router = useRouter();
const fields = ref<FieldResponse[]>([]);
const search = ref('');
const isLoading = ref(true);

const filtered = computed(() => {
  const term = search.value.trim().toLowerCase();
  if (!term) return fields.value;
  return fields.value.filter((field) =>
    [field.name, field.external_code, field.current_season_code].some((value) => value?.toLowerCase().includes(term)),
  );
});

onMounted(async () => {
  try {
    fields.value = await api.listFields();
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <div class="app-page">
    <header class="page-header">
      <div>
        <span class="page-kicker"><MapPinned :size="15" /> Cadastro territorial</span>
        <h1 class="page-title">Talhões</h1>
        <p class="page-description">Áreas permanentes com limites geográficos, safra atual e histórico operacional.</p>
      </div>
      <div class="page-actions">
        <button class="button button-primary" type="button" @click="router.push('/app/fields/new')">
          <Plus :size="18" /> Novo talhão
        </button>
      </div>
    </header>

    <div class="fields-toolbar card">
      <label class="search-box">
        <Search :size="18" />
        <input v-model="search" type="search" placeholder="Buscar por nome, código ou safra" />
      </label>
      <span>{{ filtered.length }} talhões</span>
    </div>

    <LoadingPanel v-if="isLoading" class="card" :rows="4" />
    <EmptyState
      v-else-if="!filtered.length"
      class="card"
      title="Nenhum talhão encontrado"
      description="Cadastre a primeira área permanente ou ajuste a busca."
      action-label="Cadastrar talhão"
      @action="router.push('/app/fields/new')"
    />
    <div v-else class="grid grid-3 field-grid">
      <FieldCard v-for="field in filtered" :key="field.id" :field="field" />
    </div>
  </div>
</template>

<style scoped>
.fields-toolbar { display: flex; align-items: center; justify-content: space-between; gap: 15px; margin-bottom: 18px; padding: 14px; }
.search-box { display: flex; width: min(520px, 100%); height: 42px; align-items: center; gap: 9px; padding: 0 12px; border: 1px solid var(--line); border-radius: 11px; color: var(--ink-500); background: #fff; }
.search-box input { width: 100%; border: 0; outline: 0; background: transparent; }
.fields-toolbar > span { color: var(--ink-500); font-size: .78rem; }
.field-grid { gap: 18px; }
@media (max-width: 680px) { .fields-toolbar { align-items: stretch; flex-direction: column; } }
</style>
