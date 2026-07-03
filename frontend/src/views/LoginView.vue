<script setup lang="ts">
import { ArrowRight, CheckCircle2, Database, MapPinned, ShieldCheck, Sprout } from '@lucide/vue';
import { onMounted } from 'vue';
import { useRoute, useRouter } from 'vue-router';

import BrandLogo from '@/components/common/BrandLogo.vue';
import { appConfig } from '@/config';
import { useAuthStore } from '@/stores/auth';

const auth = useAuthStore();
const route = useRoute();
const router = useRouter();

async function enterDemo(): Promise<void> {
  await auth.loginAsGuest();
  const redirect = typeof route.query.redirect === 'string' ? route.query.redirect : '/app';
  await router.replace(redirect);
}

onMounted(async () => {
  if (auth.isAuthenticated) await router.replace('/app');
});
</script>

<template>
  <main class="login-page">
    <section class="login-brand-panel">
      <BrandLogo inverse />
      <div class="login-hero-copy">
        <span class="hero-kicker">SaaS AgTech · MIP do algodão</span>
        <h1>Decisões de campo com rastreabilidade técnica.</h1>
        <p>
          Cadastre talhões, monitore alvos biológicos, valide genética, stewardship, clima,
          histórico e regras regulatórias em um único fluxo operacional.
        </p>
      </div>
      <div class="hero-features">
        <article><MapPinned :size="20" /><span><strong>Talhões e ciclos</strong><small>Geometria, cultivar e tecnologia por safra.</small></span></article>
        <article><ShieldCheck :size="20" /><span><strong>Auditor automatizado</strong><small>Checks explicáveis e fail-closed.</small></span></article>
        <article><Sprout :size="20" /><span><strong>Manejo integrado</strong><small>Químico, biológico, cultural e físico.</small></span></article>
      </div>
      <p class="demo-note">Ambiente demonstrativo com dados fictícios e sem recomendação agronômica oficial.</p>
    </section>

    <section class="login-form-panel">
      <div class="login-card card">
        <div class="login-icon"><Database :size="24" /></div>
        <span class="page-kicker">Acesso imediato</span>
        <h2>Conheça o AgriSentry - Cotton</h2>
        <p>Entre silenciosamente no tenant de demonstração e explore todos os módulos da Parte 5B.</p>

        <div class="login-checks">
          <span><CheckCircle2 :size="17" /> Dashboard com dados ricos</span>
          <span><CheckCircle2 :size="17" /> Fluxos de cadastro e scouting</span>
          <span><CheckCircle2 :size="17" /> Auditor assíncrono com polling</span>
          <span><CheckCircle2 :size="17" /> Cartilha fenológica interativa</span>
        </div>

        <button class="button button-primary login-button" type="button" :disabled="auth.isLoading" @click="enterDemo">
          <span>{{ auth.isLoading ? 'Preparando ambiente...' : 'Entrar no modo demonstração' }}</span>
          <ArrowRight :size="18" />
        </button>
        <p v-if="auth.error" class="login-error">{{ auth.error }}</p>
        <small class="mode-label">
          {{ appConfig.useMockApi ? 'Modo mock local ativo' : 'Conectado à API V2' }}
        </small>
      </div>
    </section>
  </main>
</template>

<style scoped>
.login-page {
  display: grid;
  min-height: 100vh;
  grid-template-columns: minmax(0, 1.15fr) minmax(420px, .85fr);
}
.login-brand-panel {
  position: relative;
  display: flex;
  overflow: hidden;
  flex-direction: column;
  padding: 42px 7vw 38px;
  color: #eff9f5;
  background:
    radial-gradient(circle at 15% 15%, rgb(93 181 147 / 26%), transparent 27rem),
    radial-gradient(circle at 90% 85%, rgb(178 144 65 / 15%), transparent 28rem),
    linear-gradient(145deg, #092a22, #123e31 58%, #0a3027);
}
.login-brand-panel::after {
  position: absolute;
  right: -120px;
  bottom: -140px;
  width: 480px;
  height: 480px;
  border: 1px solid rgb(255 255 255 / 8%);
  border-radius: 999px;
  content: '';
  box-shadow: 0 0 0 60px rgb(255 255 255 / 2%), 0 0 0 120px rgb(255 255 255 / 2%);
}
.login-hero-copy { position: relative; z-index: 1; max-width: 720px; margin: auto 0 48px; }
.hero-kicker { display: inline-block; margin-bottom: 18px; color: #9bcab8; font-size: .76rem; font-weight: 850; letter-spacing: .15em; text-transform: uppercase; }
h1 { max-width: 680px; margin-bottom: 20px; font-size: clamp(2.6rem, 5.5vw, 5.1rem); line-height: .98; }
.login-hero-copy p { max-width: 620px; margin-bottom: 0; color: #bad4ca; font-size: 1rem; line-height: 1.7; }
.hero-features { position: relative; z-index: 1; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px; }
.hero-features article { display: flex; gap: 11px; padding: 15px; border: 1px solid rgb(255 255 255 / 9%); border-radius: 14px; background: rgb(255 255 255 / 5%); backdrop-filter: blur(8px); }
.hero-features article > svg { flex: 0 0 auto; color: #83bca5; }
.hero-features span { display: grid; gap: 5px; }
.hero-features strong { font-size: .82rem; }
.hero-features small { color: #9fc1b4; font-size: .69rem; line-height: 1.4; }
.demo-note { position: relative; z-index: 1; margin: 20px 0 0; color: #7fa797; font-size: .7rem; }
.login-form-panel { display: grid; place-items: center; padding: 34px; background: var(--green-50); }
.login-card { width: min(100%, 470px); padding: 34px; }
.login-icon { display: grid; width: 52px; height: 52px; margin-bottom: 24px; place-items: center; border-radius: 17px; color: var(--green-800); background: var(--green-100); }
.login-card h2 { margin-bottom: 10px; font-size: 1.7rem; }
.login-card > p { color: var(--ink-500); line-height: 1.6; }
.login-checks { display: grid; gap: 10px; margin: 24px 0; }
.login-checks span { display: flex; align-items: center; gap: 9px; color: var(--ink-700); font-size: .82rem; }
.login-checks svg { color: var(--green-600); }
.login-button { width: 100%; min-height: 48px; }
.login-error { margin: 12px 0 0; color: var(--red-600) !important; font-size: .8rem; }
.mode-label { display: block; margin-top: 15px; color: var(--ink-300); text-align: center; }
@media (max-width: 980px) {
  .login-page { grid-template-columns: 1fr; }
  .login-brand-panel { min-height: 520px; padding: 30px 24px; }
  .login-hero-copy { margin: 70px 0 36px; }
  .login-form-panel { padding: 28px 18px 48px; }
}
@media (max-width: 650px) {
  .login-brand-panel { min-height: 580px; }
  .hero-features { grid-template-columns: 1fr; }
  h1 { font-size: 2.7rem; }
  .login-card { padding: 26px 22px; }
}
</style>
