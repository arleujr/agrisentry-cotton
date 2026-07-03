import { beforeEach, describe, expect, it, vi } from 'vitest';

import { demoConstants, mockApi } from '@/services/api/mock';

describe('mock API', () => {
  beforeEach(() => {
    mockApi.reset();
    vi.useFakeTimers();
  });

  async function settle<T>(
    promise: Promise<T>,
    milliseconds = 200,
  ): Promise<T> {
    await vi.advanceTimersByTimeAsync(milliseconds);
    return promise;
  }

  it('persists a newly created field', async () => {
    const createdPromise = mockApi.createField({
      name: 'Talhão Teste Automatizado',
      external_code: 'QA-01',
      jurisdiction_code: 'BR',
      timezone: 'America/Sao_Paulo',
      declared_area_ha: 32.5,
      description_i18n: { 'pt-BR': 'Criado pelo teste.' },
      metadata: {},
      boundary: null,
    });
    const created = await settle(createdPromise);

    const fieldsPromise = mockApi.listFields();
    const fields = await settle(fieldsPromise);

    expect(created.name).toBe('Talhão Teste Automatizado');
    expect(fields.some((field) => field.id === created.id)).toBe(true);
  });

  it('creates a crop cycle associated with a field', async () => {
    const cyclePromise = mockApi.createCropCycle({
      field_id: demoConstants.fieldId,
      crop_id: demoConstants.cottonId,
      cultivar_id: null,
      technology_stack_id: null,
      season_code: '2027/28-QA',
      status: 'PLANNED',
      planting_date: '2027-11-10',
      emergence_at: null,
      timezone: 'America/Sao_Paulo',
      irrigated: false,
      planting_area: null,
    });
    const cycle = await settle(cyclePromise);

    const cyclesPromise = mockApi.listCropCycles(
      demoConstants.fieldId,
    );
    const cycles = await settle(cyclesPromise);

    expect(cycle.field_id).toBe(demoConstants.fieldId);
    expect(cycles.some((item) => item.id === cycle.id)).toBe(true);
  });

  it('completes an asynchronous assessment', async () => {
    const acceptedPromise = mockApi.submitAssessment(
      demoConstants.cropCycleId,
      {
        biological_target_id: demoConstants.targetIds.palmeri,
        scouting_observation_id: null,
        application_mode: 'OVER_THE_TOP',
        planned_at: new Date().toISOString(),
        requested_candidates: [],
        requested_mixtures: [],
        weather_snapshot: {
          provider: 'unit-test',
        },
        notes: null,
      },
    );
    const accepted = await settle(acceptedPromise);

    await vi.advanceTimersByTimeAsync(1400);

    const statusPromise = mockApi.getAssessmentStatus(
      accepted.assessment_id,
    );
    const status = await settle(statusPromise);

    expect(status.status).toBe('COMPLETED');
    expect(status.final_decision).toBe(
      'ELIGIBLE_WITH_CONDITIONS',
    );

    const detailPromise = mockApi.getAssessment(
      accepted.assessment_id,
    );
    const detail = await settle(detailPromise);
    expect(detail.candidates.length).toBeGreaterThan(0);
  });
});
