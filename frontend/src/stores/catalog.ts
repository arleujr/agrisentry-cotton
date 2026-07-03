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

  async function load(cropId?: string, force = false): Promise<void> {
    if (loaded.value && !force) return;
    isLoading.value = true;
    try {
      const [cropData, companyData, cultivarData, stackData, targetData, stageData, methodData, metricData] =
        await Promise.all([
          api.listCrops(),
          api.listCompanies(),
          api.listCultivars(cropId),
          api.listTechnologyStacks(cropId),
          api.listTargets(),
          api.listCropStages(cropId),
          api.listSamplingMethods(),
          api.listMonitoringMetrics(),
        ]);
      crops.value = cropData;
      companies.value = companyData;
      cultivars.value = cultivarData;
      technologyStacks.value = stackData;
      targets.value = targetData;
      stages.value = stageData;
      samplingMethods.value = methodData;
      monitoringMetrics.value = metricData;
      loaded.value = true;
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
    return cultivars.value.find((item) => item.id === id)?.canonical_denomination ?? 'Cultivar não encontrada';
  }

  function stackName(id: string | null | undefined): string {
    if (!id) return 'Convencional / sem stack';
    const stack = technologyStacks.value.find((item) => item.id === id);
    return stack?.names_i18n?.['pt-BR'] ?? stack?.code ?? 'Stack não encontrado';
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
    load,
    targetName,
    cultivarName,
    stackName,
  };
});
