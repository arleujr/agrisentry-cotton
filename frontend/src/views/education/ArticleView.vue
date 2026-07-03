<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { ArrowLeft, BookOpenText } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import LoadingPanel from '@/components/common/LoadingPanel.vue';
import { api } from '@/services/api';
import type { KnowledgeArticle } from '@/types/domain';
import { localizedText } from '@/utils/i18n';

const route = useRoute();
const router = useRouter();
const article = ref<KnowledgeArticle | null>(null);
const isLoading = ref(true);
const slug = computed(() => String(route.params.slug));

onMounted(async () => { try { article.value = await api.getArticle(slug.value); } finally { isLoading.value = false; } });
</script>

<template>
  <div class="app-page article-page">
    <LoadingPanel v-if="isLoading" class="card" :rows="5" />
    <article v-else-if="article" class="article-layout">
      <header class="article-hero card"><button class="back-link" type="button" @click="router.back()"><ArrowLeft :size="16" /> Voltar</button><span class="page-kicker"><BookOpenText :size="15" /> {{ article.article_type }}</span><h1>{{ localizedText(article.titles_i18n) }}</h1><p>{{ localizedText(article.summaries_i18n) }}</p></header>
      <section class="article-body card"><div class="lead">{{ localizedText(article.body_i18n) }}</div><div v-for="(section, index) in article.sections" :key="index" class="article-section"><h2>{{ section.title }}</h2><p>{{ section.body }}</p></div><aside class="disclaimer"><strong>Conteúdo educacional</strong><span>Este material não substitui validação agronômica, bula, registro e responsabilidade técnica.</span></aside></section>
    </article>
  </div>
</template>

<style scoped>
.article-page { max-width: 1050px; }
.article-layout { display: grid; gap: 18px; }
.article-hero { padding: 32px; background: radial-gradient(circle at 80% 20%, rgb(255 255 255 / 16%), transparent 15rem), linear-gradient(145deg, #153f33, #2e735d); color: #fff; }
.back-link { display: inline-flex; align-items: center; gap: 6px; margin-bottom: 42px; padding: 0; cursor: pointer; color: #bfdbd0; background: transparent; font-size: .76rem; }
.article-hero .page-kicker { color: #a5cfbe; }
.article-hero h1 { max-width: 800px; margin-bottom: 13px; font-size: clamp(2rem, 4vw, 3.4rem); line-height: 1.05; }
.article-hero p { max-width: 760px; margin: 0; color: #c8ded5; line-height: 1.65; }
.article-body { padding: 34px; }
.lead { margin-bottom: 30px; color: var(--ink-700); font-size: 1.02rem; line-height: 1.8; }
.article-section { padding: 22px 0; border-top: 1px solid var(--line); }
.article-section h2 { font-size: 1.25rem; }
.article-section p { margin: 0; color: var(--ink-700); line-height: 1.75; }
.disclaimer { display: grid; gap: 5px; margin-top: 25px; padding: 16px; border-radius: 13px; color: #8b5a13; background: var(--amber-100); }
.disclaimer strong { font-size: .82rem; }
.disclaimer span { font-size: .74rem; line-height: 1.5; }
@media (max-width: 620px) { .article-hero, .article-body { padding: 22px; } }
</style>
