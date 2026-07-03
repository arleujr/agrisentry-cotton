<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { ArrowLeft, BookOpenText, ClipboardCheck, Dna, FlaskConical, Leaf, Microscope, Wrench } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import LoadingPanel from '@/components/common/LoadingPanel.vue';
import StatusBadge from '@/components/common/StatusBadge.vue';
import { api } from '@/services/api';
import type { TargetDetail } from '@/types/domain';
import { localizedText } from '@/utils/i18n';

const route = useRoute();
const router = useRouter();
const target = ref<TargetDetail | null>(null);
const isLoading = ref(true);
const id = computed(() => String(route.params.targetId));
const methodIcons: Record<string, unknown> = { CULTURAL: Leaf, MECHANICAL: Wrench, PHYSICAL: Wrench, BIOLOGICAL: Dna, CHEMICAL: FlaskConical, GENETIC: Dna };

onMounted(async () => { try { target.value = await api.getTargetDetail(id.value); } finally { isLoading.value = false; } });
</script>

<template>
  <div class="app-page">
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <template v-else-if="target">
      <header class="page-header"><div><button class="back-link" type="button" @click="router.back()"><ArrowLeft :size="16" /> Voltar</button><span class="page-kicker"><Microscope :size="15" /> {{ target.category }}</span><h1 class="page-title">{{ localizedText(target.common_names_i18n) }}</h1><p class="page-description"><em>{{ target.scientific_name }}</em> · {{ localizedText(target.descriptions_i18n, 'pt-BR', 'Ficha técnica educacional do alvo.') }}</p></div><div class="page-actions"><StatusBadge :status="target.category" /><button class="button button-primary" type="button" @click="router.push({ path: '/app/auditor', query: { targetId: target.id } })"><ClipboardCheck :size="17" /> Abrir no Auditor</button></div></header>
      <section class="hero-grid">
        <div class="target-hero card"><div class="target-symbol"><Microscope :size="42" /></div><span>{{ target.canonical_code }}</span><strong>{{ localizedText(target.common_names_i18n) }}</strong><em>{{ target.scientific_name }}</em></div>
        <div class="card identification-card"><div class="card-header"><div><h2 class="card-title">Identificação e danos</h2><p class="card-subtitle">Características para triagem em campo</p></div></div><div class="card-body info-grid"><div><span>Identificação</span><p>{{ localizedText(target.identification_i18n, 'pt-BR', 'Registre características morfológicas e evidências fotográficas.') }}</p></div><div><span>Sintomas</span><p>{{ localizedText(target.symptoms_i18n, 'pt-BR', 'Observe distribuição e evolução dos sintomas.') }}</p></div><div><span>Danos</span><p>{{ localizedText(target.damage_i18n, 'pt-BR', 'Relacione o dano ao estádio e à intensidade observada.') }}</p></div></div></div>
      </section>
      <section class="control-section"><div class="section-heading"><div><span class="page-kicker">Manejo integrado</span><h2>Opções de controle</h2></div></div><div class="control-grid"><article v-for="(option, index) in target.control_options" :key="index" class="control-card card"><span class="control-icon"><component :is="methodIcons[String(option.method_type)] ?? Leaf" :size="22" /></span><div><span class="method-type">{{ String(option.method_type).replaceAll('_', ' ') }}</span><h3>{{ localizedText(option.title_i18n as Record<string, string> | undefined, 'pt-BR', 'Método de controle') }}</h3><p>{{ localizedText(option.guidance_i18n as Record<string, string> | undefined, 'pt-BR', 'Consulte regras publicadas para o contexto.') }}</p><div v-if="Array.isArray(option.active_ingredients)" class="ingredient-list"><span v-for="ingredient in option.active_ingredients" :key="String(ingredient.id)">{{ ingredient.canonical_name }}</span></div></div></article></div></section>
      <section class="card article-card"><div class="card-header"><div><h2 class="card-title">Conteúdo relacionado</h2><p class="card-subtitle">Guias e materiais educacionais</p></div><BookOpenText :size="21" /></div><div class="card-body article-list"><button v-for="article in target.articles" :key="String(article.id)" type="button" @click="router.push(`/app/education/articles/${article.slug}`)"><div><strong>{{ localizedText(article.titles_i18n as Record<string, string>) }}</strong><span>{{ localizedText(article.summaries_i18n as Record<string, string> | undefined) }}</span></div><BookOpenText :size="18" /></button><p v-if="!target.articles.length" class="empty-copy">Nenhum artigo publicado para este alvo.</p></div></section>
    </template>
  </div>
</template>

<style scoped>
.back-link { display: inline-flex; align-items: center; gap: 6px; margin-bottom: 13px; padding: 0; cursor: pointer; color: var(--ink-500); background: transparent; font-size: .78rem; }
.hero-grid { display: grid; grid-template-columns: 320px 1fr; gap: 18px; margin-bottom: 24px; }
.target-hero { display: grid; min-height: 310px; place-items: center; align-content: center; gap: 8px; color: #fff; background: radial-gradient(circle at 30% 20%, rgb(255 255 255 / 18%), transparent 10rem), linear-gradient(145deg, #2d795f, #143f32); text-align: center; }
.target-symbol { display: grid; width: 82px; height: 82px; place-items: center; border-radius: 26px; background: rgb(255 255 255 / 12%); }
.target-hero > span { color: #a8d0c0; font-size: .68rem; font-weight: 850; letter-spacing: .12em; }
.target-hero > strong { font-size: 1.35rem; }
.target-hero > em { color: #c9e2d8; font-size: .78rem; }
.info-grid { display: grid; gap: 15px; }
.info-grid div { padding: 14px; border: 1px solid var(--line); border-radius: 12px; background: var(--surface-muted); }
.info-grid span { color: var(--green-700); font-size: .68rem; font-weight: 850; letter-spacing: .08em; text-transform: uppercase; }
.info-grid p { margin: 7px 0 0; color: var(--ink-700); font-size: .8rem; line-height: 1.55; }
.control-section { margin-bottom: 24px; }
.section-heading { margin-bottom: 13px; }
.section-heading h2 { margin: 0; }
.control-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px; }
.control-card { display: grid; grid-template-columns: auto 1fr; gap: 13px; padding: 18px; }
.control-icon { display: grid; width: 44px; height: 44px; place-items: center; border-radius: 14px; color: var(--green-800); background: var(--green-100); }
.method-type { color: var(--green-700); font-size: .64rem; font-weight: 850; letter-spacing: .1em; }
.control-card h3 { margin: 5px 0 7px; font-size: .95rem; }
.control-card p { margin: 0; color: var(--ink-500); font-size: .76rem; line-height: 1.5; }
.ingredient-list { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 11px; }
.ingredient-list span { padding: 6px 8px; border-radius: 999px; color: var(--green-800); background: var(--green-100); font-size: .67rem; font-weight: 720; }
.article-card { overflow: hidden; }
.article-list { display: grid; gap: 9px; }
.article-list button { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 13px; border: 1px solid var(--line); border-radius: 12px; cursor: pointer; color: var(--green-700); background: var(--surface-muted); text-align: left; }
.article-list button > div { display: grid; gap: 4px; }
.article-list strong { color: var(--ink-900); font-size: .8rem; }
.article-list span, .empty-copy { color: var(--ink-500); font-size: .72rem; }
@media (max-width: 850px) { .hero-grid { grid-template-columns: 1fr; } .control-grid { grid-template-columns: 1fr; } }
</style>
