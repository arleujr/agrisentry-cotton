<script setup lang="ts">
import { ArrowLeft, Map } from '@lucide/vue';
import { useRouter } from 'vue-router';
const router = useRouter();
</script>
<template><main class="not-found"><div class="card"><span><Map :size="30" /></span><h1>Página não encontrada</h1><p>O caminho informado não faz parte do módulo atual do AgriSentry - Cotton.</p><button class="button button-primary" type="button" @click="router.push('/app')"><ArrowLeft :size="17" /> Voltar ao dashboard</button></div></main></template>
<style scoped>.not-found{display:grid;min-height:100vh;place-items:center;padding:20px;background:var(--green-50)}.not-found>div{display:grid;width:min(520px,100%);justify-items:center;padding:40px;text-align:center}.not-found span{display:grid;width:64px;height:64px;margin-bottom:18px;place-items:center;border-radius:20px;color:var(--green-800);background:var(--green-100)}h1{margin-bottom:9px}p{margin-bottom:22px;color:var(--ink-500);line-height:1.6}</style>
