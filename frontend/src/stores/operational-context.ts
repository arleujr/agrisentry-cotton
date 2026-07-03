import { computed, ref } from 'vue';
import { defineStore } from 'pinia';

import { api } from '@/services/api';
import type { CropCycleResponse, FieldResponse, UUID } from '@/types/domain';

const STORAGE_KEY = 'agrisentry-operational-context-v1';

interface StoredOperationalContext {
  fieldId: UUID | null;
  cropCycleId: UUID | null;
}

function readStoredContext(): StoredOperationalContext {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return { fieldId: null, cropCycleId: null };

    const parsed = JSON.parse(raw) as Partial<StoredOperationalContext>;
    return {
      fieldId: typeof parsed.fieldId === 'string' ? parsed.fieldId : null,
      cropCycleId: typeof parsed.cropCycleId === 'string' ? parsed.cropCycleId : null,
    };
  } catch {
    return { fieldId: null, cropCycleId: null };
  }
}

export const useOperationalContextStore = defineStore('operational-context', () => {
  const stored = readStoredContext();

  const fields = ref<FieldResponse[]>([]);
  const cropCycles = ref<CropCycleResponse[]>([]);
  const selectedFieldId = ref<UUID | null>(stored.fieldId);
  const selectedCropCycleId = ref<UUID | null>(stored.cropCycleId);
  const isLoading = ref(false);
  const loaded = ref(false);
  const error = ref<string | null>(null);

  const selectedField = computed(
    () => fields.value.find((field) => field.id === selectedFieldId.value) ?? null,
  );

  const selectedCropCycle = computed(
    () => cropCycles.value.find((cycle) => cycle.id === selectedCropCycleId.value) ?? null,
  );

  const availableCropCycles = computed(() => {
    if (!selectedFieldId.value) return cropCycles.value;
    return cropCycles.value.filter((cycle) => cycle.field_id === selectedFieldId.value);
  });

  const seasonCode = computed(() => selectedCropCycle.value?.season_code ?? null);
  const hasOperationalContext = computed(
    () => selectedField.value !== null && selectedCropCycle.value !== null,
  );

  function persist(): void {
    const payload: StoredOperationalContext = {
      fieldId: selectedFieldId.value,
      cropCycleId: selectedCropCycleId.value,
    };
    localStorage.setItem(STORAGE_KEY, JSON.stringify(payload));
  }

  function findPreferredCycle(cycles: CropCycleResponse[]): CropCycleResponse | null {
    return (
      cycles.find((cycle) => cycle.status === 'ACTIVE') ??
      cycles.find((cycle) => cycle.status === 'PLANNED') ??
      cycles[0] ??
      null
    );
  }

  function reconcileSelection(): void {
    const storedCycle = cropCycles.value.find(
      (cycle) => cycle.id === selectedCropCycleId.value,
    );

    if (storedCycle) {
      selectedFieldId.value = storedCycle.field_id;
      persist();
      return;
    }

    const storedField = fields.value.find(
      (field) => field.id === selectedFieldId.value,
    );

    if (storedField) {
      const preferred = findPreferredCycle(
        cropCycles.value.filter((cycle) => cycle.field_id === storedField.id),
      );
      selectedCropCycleId.value = preferred?.id ?? null;
      persist();
      return;
    }

    const preferredCycle = findPreferredCycle(cropCycles.value);
    selectedCropCycleId.value = preferredCycle?.id ?? null;
    selectedFieldId.value = preferredCycle?.field_id ?? fields.value[0]?.id ?? null;
    persist();
  }

  async function load(force = false): Promise<void> {
    if (loaded.value && !force) return;

    isLoading.value = true;
    error.value = null;

    try {
      const [fieldData, cropCycleData] = await Promise.all([
        api.listFields(),
        api.listCropCycles(),
      ]);

      fields.value = fieldData;
      cropCycles.value = cropCycleData;
      reconcileSelection();
      loaded.value = true;
    } catch (cause) {
      error.value =
        cause instanceof Error
          ? cause.message
          : 'Não foi possível carregar o contexto operacional.';
      throw cause;
    } finally {
      isLoading.value = false;
    }
  }

  function selectField(fieldId: UUID | null): void {
    selectedFieldId.value = fieldId;

    const preferred = findPreferredCycle(
      cropCycles.value.filter((cycle) => cycle.field_id === fieldId),
    );
    selectedCropCycleId.value = preferred?.id ?? null;
    persist();
  }

  function selectCropCycle(cropCycleId: UUID | null): void {
    selectedCropCycleId.value = cropCycleId;

    const cropCycle = cropCycles.value.find((cycle) => cycle.id === cropCycleId);
    if (cropCycle) selectedFieldId.value = cropCycle.field_id;

    persist();
  }

  function clear(): void {
    fields.value = [];
    cropCycles.value = [];
    selectedFieldId.value = null;
    selectedCropCycleId.value = null;
    loaded.value = false;
    error.value = null;
    localStorage.removeItem(STORAGE_KEY);
  }

  return {
    fields,
    cropCycles,
    selectedFieldId,
    selectedCropCycleId,
    selectedField,
    selectedCropCycle,
    availableCropCycles,
    seasonCode,
    hasOperationalContext,
    isLoading,
    loaded,
    error,
    load,
    selectField,
    selectCropCycle,
    clear,
  };
});
