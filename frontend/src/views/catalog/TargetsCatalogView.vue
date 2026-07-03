<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { Bug, Search } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import LoadingPanel from '@/components/common/LoadingPanel.vue';
import { api } from '@/services/api';
import type { BiologicalTarget } from '@/types/domain';
import { localizedText } from '@/utils/i18n';

const route = useRoute();
const router = useRouter();
const targets = ref<BiologicalTarget[]>([]);
const query = ref(typeof route.query.q === 'string' ? route.query.q : '');
const category = ref('');
const isLoading = ref(true);

const filtered = computed(() => {
  const term = query.value.toLowerCase().trim();
  return targets.value.filter((target) =>
    (!category.value || target.category === category.value) &&
    (!term || [localizedText(target.common_names_i18n), target.scientific_name, target.canonical_code].some((value) => value?.toLowerCase().includes(term))),
  );
});

onMounted(async () => { try { targets.value = await api.listTargets(); } finally { isLoading.value = false; } });
</script>

<template>
  <div class="app-page">
    <header class="page-header"><div><span class="page-kicker"><Bug :size="15" /> Catálogo técnico</span><h1 class="page-title">Alvos biológicos</h1><p class="page-description">Plantas daninhas, insetos, doenças e nematoides conectados ao scouting e ao Hub Educacional.</p></div></header>
    <section class="catalog-toolbar card"><label><Search :size="17" /><input v-model="query" type="search" placeholder="Buscar por nome comum ou científico" /></label><select v-model="category" class="select"><option value="">Todas as categorias</option><option>WEED</option><option>INSECT</option><option>DISEASE</option><option>NEMATODE</option></select></section>
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <section v-else class="catalog-grid">
      <button v-for="target in filtered" :key="target.id" class="target-row card" type="button" @click="router.push(`/app/education/targets/${target.id}`)">
        <span class="target-code">{{ target.canonical_code.slice(0, 4) }}</span>
        <div><strong>{{ localizedText(target.common_names_i18n) }}</strong><em>{{ target.scientific_name }}</em><p>{{ localizedText(target.descriptions_i18n, 'pt-BR', 'Ficha educacional disponível.') }}</p></div>
        <span class="badge" :class="`category-${target.category.toLowerCase()}`">{{ target.category }}</span>
      </button>
    </section>
  </div>
</template>

<style scoped>
.catalog-toolbar { display: flex; gap: 12px; margin-bottom: 18px; padding: 12px; }
.catalog-toolbar label { display: flex; flex: 1; height: 44px; align-items: center; gap: 8px; padding: 0 12px; border: 1px solid var(--line); border-radius: 11px; color: var(--ink-500); background: #fff; }
.catalog-toolbar input { width: 100%; border: 0; outline: 0; background: transparent; }
.catalog-toolbar .select { width: 230px; }
.catalog-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 13px; }
.target-row { display: grid; grid-template-columns: auto 1fr auto; align-items: start; gap: 13px; padding: 16px; cursor: pointer; text-align: left; transition: 150ms ease; }
.target-row:hover { transform: translateY(-2px); border-color: var(--green-300); box-shadow: var(--shadow-md); }
.target-code { display: grid; width: 48px; height: 48px; place-items: center; border-radius: 14px; color: var(--green-800); background: var(--green-100); font-size: .68rem; font-weight: 900; }
.target-row > div { display: grid; gap: 4px; }
.target-row strong { font-size: .84rem; }
.target-row em { color: var(--ink-500); font-size: .7rem; }
.target-row p { margin: 5px 0 0; color: var(--ink-700); font-size: .72rem; line-height: 1.45; }
.category-insect { color: #8b5a13; background: var(--amber-100); }
.category-disease { color: var(--red-600); background: var(--red-100); }
.category-nematode { color: #5e4c86; background: #ece7f7; }
@media (max-width: 800px) { .catalog-grid { grid-template-columns: 1fr; } }
@media (max-width: 620px) { .catalog-toolbar { flex-direction: column; } .catalog-toolbar .select { width: 100%; } }
</style>
