import { createPinia, setActivePinia } from 'pinia';
import { beforeEach, describe, expect, it, vi } from 'vitest';

import { api } from '@/services/api';
import { useCatalogStore } from '@/stores/catalog';

vi.mock('@/services/api', () => ({
  api: {
    listCrops: vi.fn(),
    listCompanies: vi.fn(),
    listCultivars: vi.fn(),
    listTechnologyStacks: vi.fn(),
    listTargets: vi.fn(),
    listCropStages: vi.fn(),
    listSamplingMethods: vi.fn(),
    listMonitoringMetrics: vi.fn(),
  },
}));

const cropId = '54000000-0000-4000-8000-000000000001';
const cultivarId = '56000000-0000-4000-8000-000000000002';
const stackId = '58000000-0000-4000-8000-000000000001';

function successfulCatalogMocks(): void {
  vi.mocked(api.listCrops).mockResolvedValue([]);
  vi.mocked(api.listCompanies).mockResolvedValue([]);
  vi.mocked(api.listCultivars).mockResolvedValue([
    {
      id: cultivarId,
      crop_id: cropId,
      canonical_denomination: 'ASC DEMO TECH 200',
    },
  ]);
  vi.mocked(api.listTechnologyStacks).mockResolvedValue([
    {
      id: stackId,
      code: 'ASC_DEMO_STACK_HT_IP',
      names_i18n: { 'pt-BR': 'Stack demonstrativo HT + IP' },
    },
  ]);
  vi.mocked(api.listTargets).mockResolvedValue([]);
  vi.mocked(api.listCropStages).mockResolvedValue([]);
  vi.mocked(api.listSamplingMethods).mockResolvedValue([]);
  vi.mocked(api.listMonitoringMetrics).mockResolvedValue([]);
}

describe('catalog store', () => {
  beforeEach(() => {
    setActivePinia(createPinia());
    vi.clearAllMocks();
    successfulCatalogMocks();
  });

  it('keeps cycle genetics available when an unrelated catalog request fails', async () => {
    vi.mocked(api.listTargets).mockRejectedValue(new Error('targets unavailable'));
    const store = useCatalogStore();

    await store.load(cropId);

    expect(store.cultivarName(cultivarId)).toBe('ASC DEMO TECH 200');
    expect(store.stackName(stackId)).toBe('Stack demonstrativo HT + IP');
    expect(store.issues).toEqual([
      { source: 'targets', message: 'targets unavailable' },
    ]);
  });

  it('skips crop stages when no crop context exists', async () => {
    const store = useCatalogStore();

    await store.load();

    expect(api.listCropStages).not.toHaveBeenCalled();
    expect(store.loadedCropId).toBeNull();
  });

  it('reloads crop-specific references when the crop changes', async () => {
    const store = useCatalogStore();

    await store.load(cropId);
    await store.load('54000000-0000-4000-8000-000000000099');

    expect(api.listCultivars).toHaveBeenCalledTimes(2);
    expect(api.listTechnologyStacks).toHaveBeenCalledTimes(2);
  });
});
