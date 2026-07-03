import { createPinia, setActivePinia } from 'pinia';
import { beforeEach, describe, expect, it, vi } from 'vitest';

import { api } from '@/services/api';
import { useOperationalContextStore } from '@/stores/operational-context';
import type { CropCycleResponse, FieldResponse } from '@/types/domain';

const fields: FieldResponse[] = [
  {
    id: 'field-1',
    name: 'Talhão Norte',
    jurisdiction_code: 'BR',
    timezone: 'America/Sao_Paulo',
    registration_status: 'ACTIVE',
  },
  {
    id: 'field-2',
    name: 'Talhão Sul',
    jurisdiction_code: 'BR',
    timezone: 'America/Sao_Paulo',
    registration_status: 'ACTIVE',
  },
];

const cropCycles: CropCycleResponse[] = [
  {
    id: 'cycle-1',
    field_id: 'field-1',
    crop_id: 'cotton',
    season_code: '2026/27',
    status: 'ACTIVE',
    timezone: 'America/Sao_Paulo',
    cultivar_verification: 'VERIFIED',
    stack_verification: 'VERIFIED',
  },
  {
    id: 'cycle-2',
    field_id: 'field-2',
    crop_id: 'cotton',
    season_code: '2027/28',
    status: 'PLANNED',
    timezone: 'America/Sao_Paulo',
    cultivar_verification: 'PENDING',
    stack_verification: 'PENDING',
  },
];

describe('operational context store', () => {
  beforeEach(() => {
    setActivePinia(createPinia());
    vi.spyOn(api, 'listFields').mockResolvedValue(fields);
    vi.spyOn(api, 'listCropCycles').mockResolvedValue(cropCycles);
  });

  it('selects the active crop cycle on first load', async () => {
    const store = useOperationalContextStore();

    await store.load();

    expect(store.selectedFieldId).toBe('field-1');
    expect(store.selectedCropCycleId).toBe('cycle-1');
    expect(store.seasonCode).toBe('2026/27');
    expect(store.hasOperationalContext).toBe(true);
  });

  it('keeps field and crop cycle synchronized', async () => {
    const store = useOperationalContextStore();
    await store.load();

    store.selectField('field-2');

    expect(store.selectedFieldId).toBe('field-2');
    expect(store.selectedCropCycleId).toBe('cycle-2');
    expect(store.availableCropCycles).toHaveLength(1);
  });

  it('restores a valid persisted crop cycle', async () => {
    localStorage.setItem(
      'agrisentry-operational-context-v1',
      JSON.stringify({ fieldId: 'field-2', cropCycleId: 'cycle-2' }),
    );

    const store = useOperationalContextStore();
    await store.load();

    expect(store.selectedFieldId).toBe('field-2');
    expect(store.selectedCropCycleId).toBe('cycle-2');
  });
});
