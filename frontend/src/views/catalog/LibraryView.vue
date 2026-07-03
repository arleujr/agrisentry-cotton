<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { BookOpenText, Dna, FlaskConical, Search, Sprout } from '@lucide/vue';

import LoadingPanel from '@/components/common/LoadingPanel.vue';
import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import type { ActiveIngredient } from '@/types/domain';
import { localizedText } from '@/utils/i18n';

const catalog = useCatalogStore();
const activeIngredients = ref<ActiveIngredient[]>([]);
const tab = ref<'cultivars' | 'stacks' | 'ingredients'>('cultivars');
const query = ref('');
const isLoading = ref(true);

const items = computed<any[]>(() => {
  const term = query.value.toLowerCase().trim();
  if (tab.value === 'cultivars') return catalog.cultivars.filter((item) => !term || item.canonical_denomination.toLowerCase().includes(term));
  if (tab.value === 'stacks') return catalog.technologyStacks.filter((item) => !term || (item.names_i18n?.['pt-BR'] ?? item.code).toLowerCase().includes(term));
  return activeIngredients.value.filter((item) => !term || item.canonical_name.toLowerCase().includes(term));
});

onMounted(async () => {
  try { await catalog.load(); activeIngredients.value = await api.listActiveIngredients(); }
  finally { isLoading.value = false; }
});
</script>

<template>
  <div class="app-page">
    <header class="page-header"><div><span class="page-kicker"><BookOpenText :size="15" /> Biblioteca técnica</span><h1 class="page-title">Genética e princípios ativos</h1><p class="page-description">Read models do catálogo V2 para seleção operacional e rastreabilidade educacional.</p></div></header>
    <section class="library-toolbar card"><div class="tabs"><button :class="{ active: tab === 'cultivars' }" type="button" @click="tab = 'cultivars'"><Sprout :size="16" /> Cultivares</button><button :class="{ active: tab === 'stacks' }" type="button" @click="tab = 'stacks'"><Dna :size="16" /> Technology stacks</button><button :class="{ active: tab === 'ingredients' }" type="button" @click="tab = 'ingredients'"><FlaskConical :size="16" /> Princípios ativos</button></div><label><Search :size="17" /><input v-model="query" type="search" placeholder="Filtrar catálogo" /></label></section>
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <section v-else class="library-grid">
      <article v-for="item in items" :key="String(item.id)" class="library-card card">
        <span class="item-icon"><component :is="tab === 'cultivars' ? Sprout : tab === 'stacks' ? Dna : FlaskConical" :size="21" /></span>
        <div v-if="tab === 'cultivars'"><span class="item-type">Cultivar</span><h3>{{ item.canonical_denomination }}</h3><p>{{ localizedText(item.descriptions_i18n, 'pt-BR', 'Sem descrição publicada.') }}</p><small>{{ item.company_names?.join(', ') || 'Empresa não informada' }}</small></div>
        <div v-else-if="tab === 'stacks'"><span class="item-type">Technology stack</span><h3>{{ localizedText(item.names_i18n, 'pt-BR', item.code) }}</h3><p>{{ localizedText(item.descriptions_i18n, 'pt-BR', 'Sem descrição publicada.') }}</p><small>{{ item.traits?.length ?? 0 }} trait(s) vinculados</small></div>
        <div v-else><span class="item-type">{{ item.ingredient_kind }}</span><h3>{{ item.canonical_name }}</h3><p>{{ localizedText(item.descriptions_i18n, 'pt-BR', localizedText(item.chemical_group_i18n, 'pt-BR', 'Sem descrição pública.')) }}</p><small>Recomendações públicas não exibem marcas comerciais.</small></div>
      </article>
    </section>
  </div>
</template>

<style scoped>
.library-toolbar { display: flex; align-items: center; justify-content: space-between; gap: 14px; margin-bottom: 18px; padding: 10px; }
.tabs { display: flex; flex-wrap: wrap; gap: 5px; }
.tabs button { display: inline-flex; height: 39px; align-items: center; gap: 7px; padding: 0 11px; border-radius: 10px; cursor: pointer; color: var(--ink-500); background: transparent; font-size: .74rem; font-weight: 750; }
.tabs button.active { color: var(--green-800); background: var(--green-100); }
.library-toolbar label { display: flex; width: min(330px, 100%); height: 40px; align-items: center; gap: 8px; padding: 0 11px; border: 1px solid var(--line); border-radius: 10px; color: var(--ink-500); background: #fff; }
.library-toolbar input { width: 100%; border: 0; outline: 0; background: transparent; }
.library-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 15px; }
.library-card { display: grid; min-height: 215px; grid-template-columns: auto 1fr; align-content: start; gap: 12px; padding: 18px; }
.item-icon { display: grid; width: 42px; height: 42px; place-items: center; border-radius: 13px; color: var(--green-800); background: var(--green-100); }
.item-type { color: var(--green-700); font-size: .63rem; font-weight: 850; letter-spacing: .1em; text-transform: uppercase; }
.library-card h3 { margin: 6px 0 8px; font-size: .94rem; }
.library-card p { margin: 0 0 12px; color: var(--ink-500); font-size: .74rem; line-height: 1.5; }
.library-card small { color: var(--ink-700); font-size: .69rem; }
@media (max-width: 1000px) { .library-grid { grid-template-columns: repeat(2, 1fr); } }
@media (max-width: 720px) { .library-toolbar { align-items: stretch; flex-direction: column; } .library-toolbar label { width: 100%; } .library-grid { grid-template-columns: 1fr; } }
</style>
