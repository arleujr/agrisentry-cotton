<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue';
import { ArrowLeft, Save, Sprout } from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';
import { useUiStore } from '@/stores/ui';
import type { CropCycleCreate, FieldResponse } from '@/types/domain';

const route = useRoute();
const router = useRouter();
const catalog = useCatalogStore();
const ui = useUiStore();
const fields = ref<FieldResponse[]>([]);
const isSaving = ref(false);
const form = ref<CropCycleCreate>({
  field_id: typeof route.query.fieldId === 'string' ? route.query.fieldId : '',
  crop_id: '',
  cultivar_id: null,
  technology_stack_id: null,
  season_code: '2026/27',
  status: 'PLANNED',
  planting_date: null,
  emergence_at: null,
  timezone: 'America/Sao_Paulo',
  planned_population_ha: 90000,
  row_spacing_m: 0.9,
  irrigated: false,
  notes_i18n: { 'pt-BR': '' },
});

const eligibleStacks = computed(() => catalog.technologyStacks);
const canSave = computed(() => Boolean(form.value.field_id && form.value.crop_id && form.value.season_code));

watch(() => form.value.cultivar_id, (value) => { if (!value) form.value.technology_stack_id = null; });

onMounted(async () => {
  fields.value = await api.listFields();
  await catalog.load();
  form.value.crop_id = catalog.crops[0]?.id ?? '';
});

async function save(): Promise<void> {
  if (!canSave.value) return;
  isSaving.value = true;
  try {
    const cycle = await api.createCropCycle(form.value);
    ui.notify({ tone: 'success', title: 'Ciclo agrícola criado', description: 'A safra está pronta para scouting e auditoria.' });
    await router.replace(`/app/crop-cycles/${cycle.id}`);
  } catch (cause) {
    ui.notify({ tone: 'danger', title: 'Falha ao criar ciclo', description: cause instanceof Error ? cause.message : undefined });
  } finally { isSaving.value = false; }
}
</script>

<template>
  <div class="app-page">
    <header class="page-header"><div><button class="back-link" type="button" @click="router.back()"><ArrowLeft :size="16" /> Voltar</button><span class="page-kicker"><Sprout :size="15" /> Cadastro de safra</span><h1 class="page-title">Novo ciclo agrícola</h1><p class="page-description">Vincule a cultura, cultivar, technology stack e datas operacionais ao talhão.</p></div></header>
    <section class="card form-card">
      <div class="card-body form-grid">
        <label class="field-group"><span class="field-label">Talhão *</span><select v-model="form.field_id" class="select"><option value="">Selecione</option><option v-for="field in fields" :key="field.id" :value="field.id">{{ field.name }}</option></select></label>
        <label class="field-group"><span class="field-label">Cultura *</span><select v-model="form.crop_id" class="select"><option v-for="crop in catalog.crops" :key="crop.id" :value="crop.id">{{ crop.names_i18n?.['pt-BR'] ?? crop.code }}</option></select></label>
        <label class="field-group"><span class="field-label">Safra *</span><input v-model="form.season_code" class="input" placeholder="2026/27" /></label>
        <label class="field-group"><span class="field-label">Status inicial</span><select v-model="form.status" class="select"><option>DRAFT</option><option>PLANNED</option><option>ACTIVE</option></select></label>
        <label class="field-group"><span class="field-label">Cultivar</span><select v-model="form.cultivar_id" class="select"><option :value="null">Não informada</option><option v-for="cultivar in catalog.cultivars" :key="cultivar.id" :value="cultivar.id">{{ cultivar.canonical_denomination }}</option></select></label>
        <label class="field-group"><span class="field-label">Technology stack</span><select v-model="form.technology_stack_id" class="select"><option :value="null">Convencional / sem stack</option><option v-for="stack in eligibleStacks" :key="stack.id" :value="stack.id">{{ stack.names_i18n?.['pt-BR'] ?? stack.code }}</option></select></label>
        <label class="field-group"><span class="field-label">Data de plantio</span><input v-model="form.planting_date" class="input" type="date" /></label>
        <label class="field-group"><span class="field-label">Emergência</span><input v-model="form.emergence_at" class="input" type="datetime-local" /></label>
        <label class="field-group"><span class="field-label">População planejada/ha</span><input v-model.number="form.planned_population_ha" class="input" type="number" min="1" /></label>
        <label class="field-group"><span class="field-label">Espaçamento entre linhas (m)</span><input v-model.number="form.row_spacing_m" class="input" type="number" min="0.1" step="0.01" /></label>
        <label class="field-group checkbox-row form-span-2"><input v-model="form.irrigated" type="checkbox" /><span><strong>Ciclo irrigado</strong><small>Disponibiliza o contexto para regras específicas quando publicadas.</small></span></label>
        <label class="field-group form-span-2"><span class="field-label">Observações</span><textarea v-model="form.notes_i18n!['pt-BR']" class="textarea" placeholder="Contexto da implantação, lote de sementes, população..." /></label>
      </div>
      <footer class="form-footer"><button class="button button-ghost" type="button" @click="router.back()">Cancelar</button><button class="button button-primary" type="button" :disabled="!canSave || isSaving" @click="save"><Save :size="17" /> {{ isSaving ? 'Salvando...' : 'Criar ciclo' }}</button></footer>
    </section>
  </div>
</template>

<style scoped>
.back-link { display: inline-flex; align-items: center; gap: 6px; margin-bottom: 13px; padding: 0; cursor: pointer; color: var(--ink-500); background: transparent; font-size: .78rem; }
.form-card { overflow: hidden; }
.form-card .card-body { padding: 28px; }
.checkbox-row { display: flex; align-items: center; gap: 11px; padding: 14px; border: 1px solid var(--line); border-radius: 12px; background: var(--surface-muted); }
.checkbox-row input { width: 18px; height: 18px; accent-color: var(--green-700); }
.checkbox-row span { display: grid; gap: 3px; }
.checkbox-row strong { font-size: .82rem; }
.checkbox-row small { color: var(--ink-500); font-size: .72rem; }
.form-footer { display: flex; justify-content: flex-end; gap: 10px; padding: 16px 22px; border-top: 1px solid var(--line); background: var(--surface-muted); }
</style>
