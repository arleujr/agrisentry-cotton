<script setup lang="ts">
import { computed, ref } from 'vue';
import { ArrowLeft, ArrowRight, CheckCircle2, MapPinned, Save } from '@lucide/vue';
import { useRouter } from 'vue-router';

import FieldBoundaryEditor from '@/components/fields/FieldBoundaryEditor.vue';
import { api } from '@/services/api';
import { useUiStore } from '@/stores/ui';
import type { FieldCreate, GeoJsonGeometry } from '@/types/domain';

const router = useRouter();
const ui = useUiStore();
const step = ref(1);
const isSaving = ref(false);
const form = ref<FieldCreate>({
  name: '',
  external_code: '',
  jurisdiction_code: 'BR',
  timezone: 'America/Sao_Paulo',
  declared_area_ha: null,
  description_i18n: { 'pt-BR': '' },
  metadata: {},
  boundary: null,
});
const geometry = ref<GeoJsonGeometry | null>(null);

const canContinue = computed(() => {
  if (step.value === 1) return form.value.name.trim().length >= 2;
  if (step.value === 2) return geometry.value !== null;
  return true;
});

function next(): void {
  if (step.value < 3 && canContinue.value) step.value += 1;
}
function previous(): void {
  if (step.value > 1) step.value -= 1;
  else void router.back();
}

async function save(): Promise<void> {
  isSaving.value = true;
  try {
    form.value.boundary = geometry.value ? { geometry: geometry.value, source: 'DRAWN', source_metadata: { frontend: 'part5b' } } : null;
    const field = await api.createField(form.value);
    ui.notify({ tone: 'success', title: 'Talhão cadastrado', description: 'A área permanente já pode receber um ciclo agrícola.' });
    await router.replace(`/app/fields/${field.id}`);
  } catch (cause) {
    ui.notify({ tone: 'danger', title: 'Não foi possível salvar', description: cause instanceof Error ? cause.message : undefined });
  } finally {
    isSaving.value = false;
  }
}
</script>

<template>
  <div class="app-page wizard-page">
    <header class="page-header">
      <div>
        <span class="page-kicker"><MapPinned :size="15" /> Cadastro guiado</span>
        <h1 class="page-title">Novo talhão</h1>
        <p class="page-description">Crie a área permanente, defina o limite geográfico e revise antes de salvar.</p>
      </div>
    </header>

    <div class="wizard-layout">
      <aside class="wizard-steps card">
        <button v-for="item in 3" :key="item" type="button" :class="{ active: step === item, done: step > item }" @click="step = item">
          <span>{{ step > item ? '✓' : item }}</span>
          <div>
            <strong>{{ item === 1 ? 'Identificação' : item === 2 ? 'Limite geográfico' : 'Revisão' }}</strong>
            <small>{{ item === 1 ? 'Nome, código e área' : item === 2 ? 'Polígono WGS 84' : 'Confirme os dados' }}</small>
          </div>
        </button>
      </aside>

      <section class="wizard-card card">
        <div v-if="step === 1" class="wizard-content">
          <h2>Identificação do talhão</h2>
          <p>O cadastro permanece entre safras. Cultivar e tecnologia serão informadas no ciclo agrícola.</p>
          <div class="form-grid">
            <label class="field-group form-span-2">
              <span class="field-label">Nome do talhão *</span>
              <input v-model="form.name" class="input" placeholder="Ex.: Talhão Horizonte" />
            </label>
            <label class="field-group">
              <span class="field-label">Código interno</span>
              <input v-model="form.external_code" class="input" placeholder="Ex.: TH-01" />
            </label>
            <label class="field-group">
              <span class="field-label">Área declarada (ha)</span>
              <input v-model.number="form.declared_area_ha" class="input" type="number" min="0" step="0.01" placeholder="52,50" />
            </label>
            <label class="field-group">
              <span class="field-label">Jurisdição</span>
              <select v-model="form.jurisdiction_code" class="select"><option value="BR">Brasil</option></select>
            </label>
            <label class="field-group">
              <span class="field-label">Fuso horário</span>
              <select v-model="form.timezone" class="select"><option value="America/Sao_Paulo">America/Sao_Paulo</option></select>
            </label>
            <label class="field-group form-span-2">
              <span class="field-label">Descrição</span>
              <textarea v-model="form.description_i18n!['pt-BR']" class="textarea" placeholder="Contexto operacional, acesso, irrigação, observações..." />
            </label>
          </div>
        </div>

        <div v-else-if="step === 2" class="wizard-content">
          <h2>Limite geográfico</h2>
          <p>O PostGIS calculará área, interseções e distâncias. O editor abaixo produz um GeoJSON demonstrativo.</p>
          <FieldBoundaryEditor v-model="geometry" />
        </div>

        <div v-else class="wizard-content">
          <div class="review-icon"><CheckCircle2 :size="26" /></div>
          <h2>Revise o cadastro</h2>
          <p>O talhão será criado como área permanente. A safra será vinculada em seguida.</p>
          <div class="review-grid">
            <div><span>Nome</span><strong>{{ form.name }}</strong></div>
            <div><span>Código</span><strong>{{ form.external_code || 'Não informado' }}</strong></div>
            <div><span>Área declarada</span><strong>{{ form.declared_area_ha ?? 'Não informada' }} ha</strong></div>
            <div><span>Polígono</span><strong>{{ geometry ? 'Válido' : 'Não informado' }}</strong></div>
            <div><span>Jurisdição</span><strong>{{ form.jurisdiction_code }}</strong></div>
            <div><span>Fuso</span><strong>{{ form.timezone }}</strong></div>
          </div>
        </div>

        <footer class="wizard-footer">
          <button class="button button-ghost" type="button" @click="previous"><ArrowLeft :size="17" /> Voltar</button>
          <button v-if="step < 3" class="button button-primary" type="button" :disabled="!canContinue" @click="next">
            Continuar <ArrowRight :size="17" />
          </button>
          <button v-else class="button button-primary" type="button" :disabled="isSaving" @click="save">
            <Save :size="17" /> {{ isSaving ? 'Salvando...' : 'Salvar talhão' }}
          </button>
        </footer>
      </section>
    </div>
  </div>
</template>

<style scoped>
.wizard-layout { display: grid; grid-template-columns: 260px minmax(0, 1fr); gap: 18px; }
.wizard-steps { align-self: start; padding: 12px; }
.wizard-steps button { display: grid; width: 100%; grid-template-columns: auto 1fr; align-items: center; gap: 11px; padding: 13px; border-radius: 12px; cursor: pointer; color: var(--ink-500); background: transparent; text-align: left; }
.wizard-steps button > span { display: grid; width: 32px; height: 32px; place-items: center; border: 1px solid var(--line); border-radius: 10px; background: #fff; font-weight: 800; }
.wizard-steps button > div { display: grid; gap: 3px; }
.wizard-steps strong { color: var(--ink-700); font-size: .8rem; }
.wizard-steps small { font-size: .68rem; }
.wizard-steps button.active { background: var(--green-100); }
.wizard-steps button.active > span, .wizard-steps button.done > span { color: #fff; border-color: var(--green-700); background: var(--green-700); }
.wizard-card { overflow: hidden; }
.wizard-content { min-height: 500px; padding: 28px; }
.wizard-content > h2 { margin-bottom: 7px; }
.wizard-content > p { margin-bottom: 24px; color: var(--ink-500); line-height: 1.55; }
.wizard-footer { display: flex; justify-content: space-between; gap: 12px; padding: 16px 22px; border-top: 1px solid var(--line); background: var(--surface-muted); }
.review-icon { display: grid; width: 54px; height: 54px; margin-bottom: 18px; place-items: center; border-radius: 17px; color: var(--green-700); background: var(--green-100); }
.review-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 12px; }
.review-grid div { display: grid; gap: 5px; padding: 15px; border: 1px solid var(--line); border-radius: 12px; background: var(--surface-muted); }
.review-grid span { color: var(--ink-500); font-size: .7rem; }
.review-grid strong { font-size: .84rem; }
@media (max-width: 880px) { .wizard-layout { grid-template-columns: 1fr; } .wizard-steps { display: grid; grid-template-columns: repeat(3, 1fr); } .wizard-steps button { grid-template-columns: 1fr; justify-items: center; text-align: center; } }
@media (max-width: 620px) { .wizard-content { min-height: auto; padding: 22px 17px; } .wizard-steps small { display: none; } .review-grid { grid-template-columns: 1fr; } }
</style>
