<script setup lang="ts">
import { computed } from 'vue';
import {
  ArrowRight,
  CheckCircle2,
  ClipboardCheck,
  Clock3,
  MapPinned,
  Radar,
  ShieldCheck,
  Sprout,
  TriangleAlert,
} from '@lucide/vue';

const props = withDefaults(
  defineProps<{
    contextReady: boolean;
    seasonCode?: string | null;
    dae?: number | null;
    stageName?: string | null;
    observationCount?: number;
    detectedCount?: number;
    hasTechnologyStack?: boolean;
  }>(),
  {
    seasonCode: null,
    dae: null,
    stageName: null,
    observationCount: 0,
    detectedCount: 0,
    hasTechnologyStack: false,
  },
);

const emit = defineEmits<{
  navigate: [destination: 'cycle' | 'phenology' | 'scouting' | 'auditor' | 'stewardship'];
}>();

const scoutingReady = computed(() => props.observationCount > 0);
const decisionReady = computed(() => props.detectedCount > 0);


function observationLabel(count: number): string {
  return `${count} ${count === 1 ? 'observação' : 'observações'}`;
}

function detectionLabel(count: number): string {
  return `${count} ${count === 1 ? 'detecção' : 'detecções'}`;
}

const recommendation = computed(() => {
  if (!props.contextReady) {
    return {
      eyebrow: 'Próximo passo',
      title: 'Defina o contexto operacional',
      description: 'Selecione um talhão e um ciclo agrícola para liberar o fluxo de decisão.',
      label: 'Abrir ciclos',
      destination: 'cycle' as const,
      tone: 'neutral',
    };
  }

  if (!scoutingReady.value) {
    return {
      eyebrow: 'Próximo passo',
      title: 'Registre evidências de campo',
      description: 'Abra um scouting para transformar o contexto em dados observáveis.',
      label: 'Novo scouting',
      destination: 'scouting' as const,
      tone: 'blue',
    };
  }

  if (decisionReady.value) {
    return {
      eyebrow: 'Ação recomendada',
      title: 'Avalie as detecções recentes',
      description: `${detectionLabel(props.detectedCount)} ${props.detectedCount === 1 ? 'pede' : 'pedem'} revisão técnica antes da intervenção.`,
      label: 'Abrir Auditor',
      destination: 'auditor' as const,
      tone: 'amber',
    };
  }

  if (props.hasTechnologyStack) {
    return {
      eyebrow: 'Acompanhamento',
      title: 'Revise o plano de stewardship',
      description: 'O ciclo possui tecnologia vinculada e deve manter o plano de manejo atualizado.',
      label: 'Abrir stewardship',
      destination: 'stewardship' as const,
      tone: 'green',
    };
  }

  return {
    eyebrow: 'Acompanhamento',
    title: 'Monitore a evolução fenológica',
    description: 'Sem detecções abertas. Continue acompanhando estádio, scouting e histórico do ciclo.',
    label: 'Ver fenologia',
    destination: 'phenology' as const,
    tone: 'green',
  };
});
</script>

<template>
  <section class="field-decision-center card" aria-labelledby="field-decision-title">
    <header class="decision-header">
      <div>
        <span class="page-kicker"><ClipboardCheck :size="15" /> Central de decisão</span>
        <h2 id="field-decision-title">Do contexto à próxima ação</h2>
        <p>Uma leitura única do ciclo, estádio, scouting e prontidão para decisão técnica.</p>
      </div>
      <span class="decision-season">{{ seasonCode ?? 'Sem ciclo' }}</span>
    </header>

    <div class="decision-body">
      <ol class="decision-journey" aria-label="Fluxo operacional">
        <li :class="{ complete: contextReady }">
          <span class="journey-icon"><MapPinned :size="18" /></span>
          <div>
            <small>1. Contexto</small>
            <strong>{{ contextReady ? 'Talhão e ciclo definidos' : 'Contexto pendente' }}</strong>
            <span>{{ contextReady ? seasonCode : 'Selecione o ciclo operacional' }}</span>
          </div>
          <CheckCircle2 v-if="contextReady" :size="18" class="journey-state success" />
          <Clock3 v-else :size="18" class="journey-state" />
        </li>

        <li :class="{ complete: contextReady && dae !== null }">
          <span class="journey-icon"><Sprout :size="18" /></span>
          <div>
            <small>2. Fenologia</small>
            <strong>{{ stageName ?? 'Estádio não definido' }}</strong>
            <span>{{ dae === null ? 'DAE indisponível' : `${dae} DAE no ciclo atual` }}</span>
          </div>
          <button type="button" aria-label="Abrir guia fenológico" @click="emit('navigate', 'phenology')">
            <ArrowRight :size="17" />
          </button>
        </li>

        <li :class="{ complete: scoutingReady, warning: detectedCount > 0 }">
          <span class="journey-icon"><Radar :size="18" /></span>
          <div>
            <small>3. Scouting</small>
            <strong>
              {{ observationCount ? observationLabel(observationCount) : 'Sem observações' }}
            </strong>
            <span>{{ detectionLabel(detectedCount) }} no ciclo</span>
          </div>
          <button type="button" aria-label="Abrir scouting" @click="emit('navigate', 'scouting')">
            <ArrowRight :size="17" />
          </button>
        </li>

        <li :class="{ complete: decisionReady }">
          <span class="journey-icon"><ShieldCheck :size="18" /></span>
          <div>
            <small>4. Decisão</small>
            <strong>{{ decisionReady ? 'Revisão técnica recomendada' : 'Monitoramento ativo' }}</strong>
            <span>{{ hasTechnologyStack ? 'Stewardship vinculado ao ciclo' : 'Sem stack tecnológico' }}</span>
          </div>
          <button type="button" aria-label="Abrir Auditor" @click="emit('navigate', 'auditor')">
            <ArrowRight :size="17" />
          </button>
        </li>
      </ol>

      <aside class="decision-recommendation" :class="`tone-${recommendation.tone}`">
        <div class="recommendation-icon">
          <TriangleAlert v-if="recommendation.tone === 'amber'" :size="22" />
          <ClipboardCheck v-else-if="recommendation.destination === 'auditor'" :size="22" />
          <Radar v-else-if="recommendation.destination === 'scouting'" :size="22" />
          <ShieldCheck v-else :size="22" />
        </div>
        <span>{{ recommendation.eyebrow }}</span>
        <h3>{{ recommendation.title }}</h3>
        <p>{{ recommendation.description }}</p>
        <button type="button" @click="emit('navigate', recommendation.destination)">
          {{ recommendation.label }} <ArrowRight :size="17" />
        </button>
      </aside>
    </div>
  </section>
</template>

<style scoped>
.field-decision-center { overflow: hidden; }
.decision-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 18px;
  padding: 22px 24px 18px;
  border-bottom: 1px solid var(--line);
}
.decision-header h2 { margin: 5px 0 6px; font-size: 1.2rem; }
.decision-header p { max-width: 680px; margin: 0; color: var(--ink-500); font-size: .78rem; line-height: 1.5; }
.decision-season {
  padding: 7px 10px;
  border: 1px solid var(--green-200);
  border-radius: 999px;
  color: var(--green-800);
  background: var(--green-100);
  font-size: .68rem;
  font-weight: 820;
  white-space: nowrap;
}
.decision-body {
  display: grid;
  grid-template-columns: minmax(0, 1.5fr) minmax(280px, .65fr);
  gap: 18px;
  padding: 18px;
}
.decision-journey { display: grid; gap: 8px; margin: 0; padding: 0; list-style: none; }
.decision-journey li {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto;
  align-items: center;
  gap: 12px;
  min-height: 72px;
  padding: 11px 12px;
  border: 1px solid var(--line);
  border-radius: 13px;
  background: var(--surface);
}
.decision-journey li.complete { border-color: var(--green-200); background: #f8fbfa; }
.decision-journey li.warning { border-color: var(--amber-200); background: #fffaf1; }
.journey-icon {
  display: grid;
  width: 38px;
  height: 38px;
  place-items: center;
  border-radius: 11px;
  color: var(--green-700);
  background: var(--green-100);
}
.warning .journey-icon { color: #8b5a13; background: var(--amber-100); }
.decision-journey small { display: block; margin-bottom: 3px; color: var(--ink-400); font-size: .61rem; font-weight: 820; letter-spacing: .07em; text-transform: uppercase; }
.decision-journey strong { display: block; margin-bottom: 3px; color: var(--ink-900); font-size: .78rem; }
.decision-journey span { color: var(--ink-500); font-size: .68rem; line-height: 1.4; }
.decision-journey button,
.journey-state {
  display: grid;
  width: 34px;
  height: 34px;
  place-items: center;
  border-radius: 10px;
  color: var(--ink-500);
  background: var(--surface-muted);
}
.decision-journey button { cursor: pointer; }
.decision-journey button:hover { color: var(--green-800); background: var(--green-100); }
.journey-state.success { color: var(--green-700); background: var(--green-100); }
.decision-recommendation {
  display: flex;
  min-height: 100%;
  flex-direction: column;
  align-items: flex-start;
  padding: 20px;
  border-radius: 16px;
  color: var(--ink-900);
  background: var(--surface-muted);
}
.recommendation-icon { display: grid; width: 42px; height: 42px; margin-bottom: auto; place-items: center; border-radius: 13px; background: rgb(255 255 255 / 72%); }
.decision-recommendation > span { margin-top: 24px; font-size: .62rem; font-weight: 850; letter-spacing: .1em; text-transform: uppercase; opacity: .72; }
.decision-recommendation h3 { margin: 7px 0 8px; font-size: 1.04rem; }
.decision-recommendation p { margin: 0 0 18px; font-size: .72rem; line-height: 1.55; opacity: .8; }
.decision-recommendation button { display: inline-flex; align-items: center; gap: 7px; margin-top: auto; padding: 9px 11px; border-radius: 10px; cursor: pointer; color: inherit; background: rgb(255 255 255 / 78%); font-size: .7rem; font-weight: 820; }
.tone-blue { color: #1d4f73; background: #eaf4fb; }
.tone-amber { color: #74430c; background: #fff0d2; }
.tone-green { color: var(--green-900); background: var(--green-100); }
.tone-neutral { color: var(--ink-800); background: var(--surface-muted); }
@media (max-width: 940px) {
  .decision-body { grid-template-columns: 1fr; }
  .recommendation-icon { margin-bottom: 0; }
}
@media (max-width: 640px) {
  .decision-header { display: grid; padding: 18px; }
  .decision-body { padding: 12px; }
  .decision-journey li { grid-template-columns: auto minmax(0, 1fr); }
  .decision-journey li > :last-child { display: none; }
}
</style>
