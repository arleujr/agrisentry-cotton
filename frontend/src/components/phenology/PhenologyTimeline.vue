<script setup lang="ts">
import { computed, ref, watch } from 'vue';
import { ArrowRight, CalendarRange, ChevronLeft, ChevronRight } from '@lucide/vue';
import { useRouter } from 'vue-router';

import CottonStageIllustration from './CottonStageIllustration.vue';
import type { StageGuideStage } from '@/types/domain';
import { localizedText } from '@/utils/i18n';

const props = withDefaults(
  defineProps<{
    stages: StageGuideStage[];
    currentDae?: number | null;
    compact?: boolean;
  }>(),
  { currentDae: null, compact: false },
);

const router = useRouter();
const currentIndex = computed(() => {
  if (props.currentDae == null) return 0;
  const index = props.stages.findIndex(
    (stage) =>
      (stage.dae_start == null || props.currentDae! >= stage.dae_start) &&
      (stage.dae_end == null || props.currentDae! <= stage.dae_end),
  );
  return index >= 0 ? index : Math.max(0, props.stages.length - 1);
});
const selectedIndex = ref(currentIndex.value);
watch(currentIndex, (index) => {
  if (selectedIndex.value >= props.stages.length) selectedIndex.value = index;
});
const selected = computed(() => props.stages[selectedIndex.value] ?? props.stages[0]);

function previous(): void {
  selectedIndex.value = Math.max(0, selectedIndex.value - 1);
}
function next(): void {
  selectedIndex.value = Math.min(props.stages.length - 1, selectedIndex.value + 1);
}
</script>

<template>
  <section class="timeline card" :class="{ compact }">
    <header class="timeline-header">
      <div>
        <span class="page-kicker"><CalendarRange :size="15" /> Cartilha interativa</span>
        <h2>Jornada fenológica do algodão</h2>
        <p>Selecione uma fase para explorar alvos, monitoramento e métodos de controle integrado.</p>
      </div>
      <button class="button button-secondary timeline-open" type="button" @click="router.push('/app/education/stages')">
        Abrir guia completo <ArrowRight :size="16" />
      </button>
    </header>

    <div v-if="stages.length" class="timeline-body">
      <div class="stage-selector" role="tablist" aria-label="Estádios fenológicos">
        <button
          v-for="(stage, index) in stages"
          :key="stage.crop_stage_id"
          class="stage-tab"
          :class="{ active: index === selectedIndex, current: index === currentIndex }"
          type="button"
          role="tab"
          :aria-selected="index === selectedIndex"
          @click="selectedIndex = index"
        >
          <span class="stage-code">{{ stage.stage_code }}</span>
          <span class="stage-name">{{ localizedText(stage.names_i18n) }}</span>
          <small>{{ stage.dae_start ?? '—' }}–{{ stage.dae_end ?? '—' }} DAE</small>
        </button>
        <span class="stage-track" />
      </div>

      <Transition name="fade" mode="out-in">
        <div v-if="selected" :key="selected.crop_stage_id" class="stage-detail">
          <div class="stage-plant">
            <CottonStageIllustration :stage="selected.stage_code" active />
            <span class="plant-label">{{ selected.stage_code }}</span>
          </div>
          <div class="stage-copy">
            <span class="stage-eyebrow">Fase selecionada</span>
            <h3>{{ localizedText(selected.names_i18n) }}</h3>
            <p>{{ localizedText(selected.descriptions_i18n, 'pt-BR', 'Consulte alvos e práticas relacionadas a esta fase.') }}</p>
            <div class="target-pills">
              <button
                v-for="target in selected.targets.slice(0, compact ? 3 : 5)"
                :key="target.card_id"
                type="button"
                @click="router.push(`/app/education/targets/${target.biological_target_id}`)"
              >
                <span :class="`category-dot category-${target.target_category.toLowerCase()}`" />
                {{ localizedText(target.common_names_i18n) }}
              </button>
            </div>
          </div>
          <div class="stage-navigation">
            <button type="button" :disabled="selectedIndex === 0" aria-label="Fase anterior" @click="previous">
              <ChevronLeft :size="20" />
            </button>
            <span>{{ selectedIndex + 1 }} / {{ stages.length }}</span>
            <button type="button" :disabled="selectedIndex === stages.length - 1" aria-label="Próxima fase" @click="next">
              <ChevronRight :size="20" />
            </button>
          </div>
        </div>
      </Transition>
    </div>
  </section>
</template>

<style scoped>
.timeline { overflow: hidden; }
.timeline-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 20px;
  padding: 24px 25px 8px;
}
.timeline-header h2 { margin-bottom: 7px; font-size: 1.35rem; }
.timeline-header p { max-width: 680px; margin-bottom: 0; color: var(--ink-500); font-size: .86rem; line-height: 1.55; }
.timeline-body { padding: 8px 25px 24px; }
.stage-selector {
  position: relative;
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 10px;
  margin: 16px 0 12px;
}
.stage-track {
  position: absolute;
  z-index: 0;
  top: 27px;
  right: 9%;
  left: 9%;
  height: 2px;
  background: linear-gradient(90deg, var(--green-300), var(--sand-200));
}
.stage-tab {
  position: relative;
  z-index: 1;
  display: grid;
  justify-items: center;
  gap: 4px;
  padding: 0 8px 12px;
  cursor: pointer;
  color: var(--ink-500);
  background: transparent;
}
.stage-code {
  display: grid;
  width: 54px;
  height: 54px;
  place-items: center;
  border: 5px solid #fff;
  border-radius: 999px;
  color: var(--green-800);
  background: var(--green-100);
  box-shadow: 0 0 0 1px var(--green-200), var(--shadow-sm);
  font-size: 1.05rem;
  font-weight: 900;
  transition: 160ms ease;
}
.stage-tab.active .stage-code { color: #fff; background: var(--green-700); box-shadow: 0 0 0 2px var(--green-300), 0 8px 18px rgb(36 101 83 / 25%); transform: translateY(-2px); }
.stage-tab.current::after { position: absolute; top: -7px; content: 'Atual'; color: var(--amber-500); font-size: .6rem; font-weight: 850; text-transform: uppercase; }
.stage-name { margin-top: 3px; color: var(--ink-900); font-size: .78rem; font-weight: 760; text-align: center; }
.stage-tab small { font-size: .66rem; }
.stage-detail {
  position: relative;
  display: grid;
  min-height: 240px;
  grid-template-columns: 230px 1fr auto;
  align-items: center;
  gap: 24px;
  overflow: hidden;
  padding: 18px 20px;
  border: 1px solid var(--green-100);
  border-radius: 18px;
  background:
    radial-gradient(circle at 15% 40%, rgb(102 174 144 / 20%), transparent 17rem),
    linear-gradient(135deg, var(--green-50), #fffdf7);
}
.stage-plant { position: relative; height: 205px; }
.plant-label { position: absolute; bottom: 12px; left: 50%; display: grid; width: 36px; height: 36px; place-items: center; transform: translateX(-50%); border-radius: 999px; color: #fff; background: var(--green-800); font-weight: 900; box-shadow: var(--shadow-sm); }
.stage-copy { max-width: 680px; }
.stage-eyebrow { display: block; margin-bottom: 6px; color: var(--green-700); font-size: .7rem; font-weight: 850; letter-spacing: .11em; text-transform: uppercase; }
.stage-copy h3 { margin-bottom: 8px; font-size: 1.45rem; }
.stage-copy p { margin-bottom: 16px; color: var(--ink-700); font-size: .86rem; line-height: 1.6; }
.target-pills { display: flex; flex-wrap: wrap; gap: 8px; }
.target-pills button { display: inline-flex; align-items: center; gap: 7px; padding: 8px 10px; border: 1px solid var(--line); border-radius: 999px; cursor: pointer; color: var(--ink-700); background: rgb(255 255 255 / 85%); font-size: .73rem; font-weight: 720; }
.target-pills button:hover { border-color: var(--green-300); color: var(--green-800); }
.category-dot { width: 7px; height: 7px; border-radius: 999px; background: var(--green-500); }
.category-insect { background: var(--amber-500); }
.category-disease { background: var(--red-600); }
.category-nematode { background: #7c68a7; }
.stage-navigation { display: grid; justify-items: center; gap: 8px; color: var(--ink-500); font-size: .69rem; }
.stage-navigation button { display: grid; width: 38px; height: 38px; place-items: center; border: 1px solid var(--line); border-radius: 11px; cursor: pointer; color: var(--green-700); background: #fff; }
.stage-navigation button:disabled { cursor: not-allowed; opacity: .35; }
.compact .stage-detail { min-height: 210px; grid-template-columns: 190px 1fr auto; }
.compact .stage-plant { height: 180px; }
@media (max-width: 850px) {
  .timeline-header { display: grid; }
  .timeline-open { justify-self: start; }
  .stage-detail { grid-template-columns: 170px 1fr; }
  .stage-navigation { position: absolute; right: 14px; bottom: 14px; grid-template-columns: auto auto auto; align-items: center; }
}
@media (max-width: 620px) {
  .timeline-header, .timeline-body { padding-right: 17px; padding-left: 17px; }
  .stage-selector { overflow-x: auto; grid-template-columns: repeat(4, 120px); justify-content: start; padding-bottom: 4px; }
  .stage-track { display: none; }
  .stage-detail { grid-template-columns: 1fr; padding-bottom: 62px; text-align: center; }
  .stage-plant { height: 170px; }
  .target-pills { justify-content: center; }
  .stage-navigation { right: 50%; transform: translateX(50%); }
}
</style>
