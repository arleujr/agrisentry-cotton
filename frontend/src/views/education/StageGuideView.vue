<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { BookOpenText, Filter, Leaf, Search } from '@lucide/vue';
import { useRouter } from 'vue-router';

import LoadingPanel from '@/components/common/LoadingPanel.vue';
import CottonStageIllustration from '@/components/phenology/CottonStageIllustration.vue';
import { api } from '@/services/api';
import type { StageGuideStage } from '@/types/domain';
import { localizedText } from '@/utils/i18n';

const router = useRouter();
const stages = ref<StageGuideStage[]>([]);
const selectedStageId = ref('');
const category = ref('');
const search = ref('');
const isLoading = ref(true);

const selected = computed(() => stages.value.find((stage) => stage.crop_stage_id === selectedStageId.value) ?? stages.value[0]);
const targets = computed(() => {
  const term = search.value.toLowerCase().trim();
  return (selected.value?.targets ?? []).filter((target) =>
    (!category.value || target.target_category === category.value) &&
    (!term || [localizedText(target.common_names_i18n), target.scientific_name, target.canonical_code].some((value) => value?.toLowerCase().includes(term))),
  );
});

onMounted(async () => {
  try {
    stages.value = await api.getStageGuide();
    selectedStageId.value = stages.value[0]?.crop_stage_id ?? '';
  } finally { isLoading.value = false; }
});
</script>

<template>
  <div class="app-page">
    <header class="page-header"><div><span class="page-kicker"><Leaf :size="15" /> Cartilha fenológica</span><h1 class="page-title">Guia visual do algodão</h1><p class="page-description">Navegue por fase, identifique alvos relevantes e explore todos os métodos de controle integrado.</p></div></header>
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <template v-else>
      <section class="stage-nav card">
        <button v-for="stage in stages" :key="stage.crop_stage_id" type="button" :class="{ active: stage.crop_stage_id === selectedStageId }" @click="selectedStageId = stage.crop_stage_id">
          <span>{{ stage.stage_code }}</span><div><strong>{{ localizedText(stage.names_i18n) }}</strong><small>{{ stage.dae_start ?? '—' }}–{{ stage.dae_end ?? '—' }} DAE</small></div>
        </button>
      </section>
      <section v-if="selected" class="stage-hero card">
        <div class="plant"><CottonStageIllustration :stage="selected.stage_code" active /></div>
        <div class="stage-copy"><span class="page-kicker">Fase {{ selected.stage_code }}</span><h2>{{ localizedText(selected.names_i18n) }}</h2><p>{{ localizedText(selected.descriptions_i18n) }}</p><div class="stage-stat"><strong>{{ selected.targets.length }}</strong><span>alvos mapeados nesta fase</span></div></div>
      </section>
      <section class="target-toolbar card">
        <label class="search-box"><Search :size="17" /><input v-model="search" type="search" placeholder="Buscar alvo" /></label>
        <label class="filter-box"><Filter :size="17" /><select v-model="category"><option value="">Todas as categorias</option><option>WEED</option><option>INSECT</option><option>DISEASE</option><option>NEMATODE</option></select></label>
      </section>
      <section class="target-grid">
        <button v-for="target in targets" :key="target.card_id" class="target-card card" type="button" @click="router.push(`/app/education/targets/${target.biological_target_id}`)">
          <div class="target-visual" :class="`visual-${target.target_category.toLowerCase()}`"><BookOpenText :size="26" /><span>{{ target.target_category }}</span></div>
          <div class="target-copy"><span class="window-label">{{ target.target_window_type.replaceAll('_', ' ') }}</span><h3>{{ localizedText(target.common_names_i18n) }}</h3><em>{{ target.scientific_name }}</em><p>{{ localizedText(target.headline_i18n, 'pt-BR', localizedText(target.guidance_i18n)) }}</p></div>
        </button>
      </section>
    </template>
  </div>
</template>

<style scoped>
.stage-nav { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px; margin-bottom: 18px; padding: 10px; }
.stage-nav button { display: grid; grid-template-columns: auto 1fr; align-items: center; gap: 10px; padding: 12px; border-radius: 12px; cursor: pointer; color: var(--ink-700); background: transparent; text-align: left; }
.stage-nav button > span { display: grid; width: 42px; height: 42px; place-items: center; border-radius: 13px; color: var(--green-800); background: var(--green-100); font-weight: 900; }
.stage-nav button > div { display: grid; gap: 3px; }
.stage-nav strong { font-size: .79rem; }
.stage-nav small { color: var(--ink-500); font-size: .66rem; }
.stage-nav button.active { color: #fff; background: var(--green-800); }
.stage-nav button.active > span { color: var(--green-950); background: #d9eee5; }
.stage-nav button.active small { color: #a9c9bd; }
.stage-hero { display: grid; grid-template-columns: 260px 1fr; align-items: center; overflow: hidden; margin-bottom: 18px; padding: 20px 30px; background: radial-gradient(circle at 12% 40%, rgb(74 151 120 / 20%), transparent 17rem), linear-gradient(135deg, var(--green-50), #fffdf8); }
.plant { height: 230px; }
.stage-copy h2 { margin-bottom: 8px; font-size: 2rem; }
.stage-copy p { max-width: 720px; color: var(--ink-700); line-height: 1.65; }
.stage-stat { display: flex; align-items: baseline; gap: 8px; margin-top: 18px; }
.stage-stat strong { color: var(--green-700); font-size: 2rem; }
.stage-stat span { color: var(--ink-500); font-size: .78rem; }
.target-toolbar { display: flex; gap: 12px; margin-bottom: 18px; padding: 12px; }
.search-box, .filter-box { display: flex; height: 42px; align-items: center; gap: 8px; padding: 0 11px; border: 1px solid var(--line); border-radius: 11px; color: var(--ink-500); background: #fff; }
.search-box { flex: 1; }
.search-box input, .filter-box select { width: 100%; border: 0; outline: 0; background: transparent; }
.target-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; }
.target-card { overflow: hidden; cursor: pointer; text-align: left; transition: 160ms ease; }
.target-card:hover { transform: translateY(-3px); border-color: var(--green-300); box-shadow: var(--shadow-md); }
.target-visual { display: flex; height: 105px; align-items: flex-end; justify-content: space-between; padding: 15px; color: #fff; background: linear-gradient(145deg, #367d65, #174b3b); }
.visual-insect { background: linear-gradient(145deg, #b37b29, #754c12); }
.visual-disease { background: linear-gradient(145deg, #a34f48, #6f2f2b); }
.visual-nematode { background: linear-gradient(145deg, #7561a0, #4e3d76); }
.target-visual span { font-size: .65rem; font-weight: 850; letter-spacing: .12em; }
.target-copy { padding: 17px; }
.window-label { display: inline-block; margin-bottom: 8px; color: var(--green-700); font-size: .66rem; font-weight: 850; letter-spacing: .08em; }
.target-copy h3 { margin-bottom: 4px; font-size: .98rem; }
.target-copy em { color: var(--ink-500); font-size: .72rem; }
.target-copy p { margin: 12px 0 0; color: var(--ink-700); font-size: .77rem; line-height: 1.5; }
@media (max-width: 950px) { .target-grid { grid-template-columns: repeat(2, 1fr); } }
@media (max-width: 700px) { .stage-nav { grid-template-columns: 1fr 1fr; } .stage-hero { grid-template-columns: 1fr; text-align: center; } .target-toolbar { flex-direction: column; } .target-grid { grid-template-columns: 1fr; } }
</style>
