import { ref } from 'vue';
import { defineStore } from 'pinia';

import { api } from '@/services/api';
import type {
  BiologicalTarget,
  CatalogCompany,
  CatalogCrop,
  CatalogCultivar,
  CropStage,
  MonitoringMetric,
  SamplingMethod,
  TechnologyStack,
} from '@/types/domain';

export interface CatalogLoadIssue {
  source: string;
  message: string;
}

function issueMessage(reason: unknown): string {
  return reason instanceof Error ? reason.message : 'Falha ao carregar dados do catálogo.';
}

export const useCatalogStore = defineStore('catalog', () => {
  const crops = ref<CatalogCrop[]>([]);
  const companies = ref<CatalogCompany[]>([]);
  const cultivars = ref<CatalogCultivar[]>([]);
  const technologyStacks = ref<TechnologyStack[]>([]);
  const targets = ref<BiologicalTarget[]>([]);
  const stages = ref<CropStage[]>([]);
  const samplingMethods = ref<SamplingMethod[]>([]);
  const monitoringMetrics = ref<MonitoringMetric[]>([]);
  const isLoading = ref(false);
  const loaded = ref(false);
  const loadedCropId = ref<string | null>(null);
  const issues = ref<CatalogLoadIssue[]>([]);

  async function load(cropId?: string, force = false): Promise<void> {
    const normalizedCropId = cropId ?? null;
    const sameContext = loadedCropId.value === normalizedCropId;

    if (loaded.value && sameContext && issues.value.length === 0 && !force) return;

    isLoading.value = true;
    issues.value = [];

    try {
      const results = await Promise.allSettled([
        api.listCrops(),
        api.listCompanies(),
        api.listCultivars(cropId),
        api.listTechnologyStacks(cropId),
        api.listTargets(),
        cropId ? api.listCropStages(cropId) : Promise.resolve<CropStage[]>([]),
        api.listSamplingMethods(),
        api.listMonitoringMetrics(),
      ]);

      const [
        cropResult,
        companyResult,
        cultivarResult,
        stackResult,
        targetResult,
        stageResult,
        methodResult,
        metricResult,
      ] = results;

      if (cropResult.status === 'fulfilled') crops.value = cropResult.value;
      else issues.value.push({ source: 'crops', message: issueMessage(cropResult.reason) });

      if (companyResult.status === 'fulfilled') companies.value = companyResult.value;
      else issues.value.push({ source: 'companies', message: issueMessage(companyResult.reason) });

      if (cultivarResult.status === 'fulfilled') cultivars.value = cultivarResult.value;
      else issues.value.push({ source: 'cultivars', message: issueMessage(cultivarResult.reason) });

      if (stackResult.status === 'fulfilled') technologyStacks.value = stackResult.value;
      else issues.value.push({ source: 'technology-stacks', message: issueMessage(stackResult.reason) });

      if (targetResult.status === 'fulfilled') targets.value = targetResult.value;
      else issues.value.push({ source: 'targets', message: issueMessage(targetResult.reason) });

      if (stageResult.status === 'fulfilled') stages.value = stageResult.value;
      else issues.value.push({ source: 'crop-stages', message: issueMessage(stageResult.reason) });

      if (methodResult.status === 'fulfilled') samplingMethods.value = methodResult.value;
      else issues.value.push({ source: 'sampling-methods', message: issueMessage(methodResult.reason) });

      if (metricResult.status === 'fulfilled') monitoringMetrics.value = metricResult.value;
      else issues.value.push({ source: 'monitoring-metrics', message: issueMessage(metricResult.reason) });

      loaded.value = true;
      loadedCropId.value = normalizedCropId;
    } finally {
      isLoading.value = false;
    }
  }

  function targetName(id: string): string {
    const target = targets.value.find((item) => item.id === id);
    return target?.common_names_i18n?.['pt-BR'] ?? target?.scientific_name ?? 'Alvo não identificado';
  }

  function cultivarName(id: string | null | undefined): string {
    if (!id) return 'Não informada';
    const cultivar = cultivars.value.find((item) => item.id === id);
    if (cultivar) return cultivar.canonical_denomination;
    return isLoading.value ? 'Carregando cultivar...' : 'Referência de cultivar indisponível';
  }

  function stackName(id: string | null | undefined): string {
    if (!id) return 'Convencional / sem stack';
    const stack = technologyStacks.value.find((item) => item.id === id);
    if (stack) return stack.names_i18n?.['pt-BR'] ?? stack.code;
    return isLoading.value ? 'Carregando tecnologia...' : 'Referência de tecnologia indisponível';
  }

  return {
    crops,
    companies,
    cultivars,
    technologyStacks,
    targets,
    stages,
    samplingMethods,
    monitoringMetrics,
    isLoading,
    loaded,
    loadedCropId,
    issues,
    load,
    targetName,
    cultivarName,
    stackName,
  };
});
