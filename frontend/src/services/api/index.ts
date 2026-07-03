import { appConfig } from '@/config';
import type {
  ActiveIngredient,
  AssessmentAccepted,
  AssessmentCreate,
  AssessmentDetail,
  AssessmentStatus,
  BiologicalTarget,
  CatalogCompany,
  CatalogCrop,
  CatalogCultivar,
  CropCycleCreate,
  CropCycleResponse,
  CropStage,
  FieldBoundaryInput,
  FieldCreate,
  FieldResponse,
  GuestSession,
  KnowledgeArticle,
  MonitoringMetric,
  SamplingMethod,
  ScoutingObservationCreate,
  ScoutingObservationResponse,
  ScoutingSessionCreate,
  ScoutingSessionResponse,
  StageGuideStage,
  StewardshipPlan,
  StewardshipProgram,
  TargetDetail,
  TechnologyStack,
  UUID,
} from '@/types/domain';

import { apiRequest, queryString } from './client';
import { mockApi } from './mock';

const useMock = appConfig.useMockApi;

function jsonBody(value: unknown): string {
  return JSON.stringify(value);
}

function idempotencyHeaders(prefix: string): HeadersInit {
  return { 'Idempotency-Key': `${prefix}-${crypto.randomUUID()}` };
}

export const api = {
  guestLogin(): Promise<GuestSession> {
    return useMock
      ? mockApi.guestLogin()
      : apiRequest<GuestSession>('/v2/auth/guest', { method: 'POST' });
  },

  listFields(): Promise<FieldResponse[]> {
    return useMock ? mockApi.listFields() : apiRequest<FieldResponse[]>('/v2/fields');
  },
  getField(id: UUID): Promise<FieldResponse> {
    return useMock ? mockApi.getField(id) : apiRequest<FieldResponse>(`/v2/fields/${id}`);
  },
  createField(payload: FieldCreate): Promise<FieldResponse> {
    return useMock
      ? mockApi.createField(payload)
      : apiRequest<FieldResponse>('/v2/fields', {
          method: 'POST',
          headers: idempotencyHeaders('field'),
          body: jsonBody(payload),
        });
  },
  updateField(id: UUID, payload: Partial<FieldCreate> & { registration_status?: string }): Promise<FieldResponse> {
    return useMock
      ? mockApi.updateField(id, payload)
      : apiRequest<FieldResponse>(`/v2/fields/${id}`, {
          method: 'PATCH',
          body: jsonBody(payload),
        });
  },
  setFieldBoundary(id: UUID, boundary: FieldBoundaryInput): Promise<FieldResponse> {
    return useMock
      ? mockApi.setFieldBoundary(id, boundary)
      : apiRequest<FieldResponse>(`/v2/fields/${id}/boundary`, {
          method: 'PUT',
          body: jsonBody(boundary),
        });
  },

  listCropCycles(fieldId?: UUID): Promise<CropCycleResponse[]> {
    return useMock
      ? mockApi.listCropCycles(fieldId)
      : apiRequest<CropCycleResponse[]>(`/v2/crop-cycles${queryString({ field_id: fieldId })}`);
  },
  getCropCycle(id: UUID): Promise<CropCycleResponse> {
    return useMock ? mockApi.getCropCycle(id) : apiRequest<CropCycleResponse>(`/v2/crop-cycles/${id}`);
  },
  createCropCycle(payload: CropCycleCreate): Promise<CropCycleResponse> {
    return useMock
      ? mockApi.createCropCycle(payload)
      : apiRequest<CropCycleResponse>('/v2/crop-cycles', {
          method: 'POST',
          headers: idempotencyHeaders('cycle'),
          body: jsonBody(payload),
        });
  },
  updateCropCycle(id: UUID, payload: Partial<CropCycleCreate>): Promise<CropCycleResponse> {
    return useMock
      ? mockApi.updateCropCycle(id, payload)
      : apiRequest<CropCycleResponse>(`/v2/crop-cycles/${id}`, {
          method: 'PATCH',
          body: jsonBody(payload),
        });
  },

  listScoutingSessions(cropCycleId: UUID): Promise<ScoutingSessionResponse[]> {
    return useMock
      ? mockApi.listScoutingSessions(cropCycleId)
      : apiRequest<ScoutingSessionResponse[]>(`/v2/crop-cycles/${cropCycleId}/scouting-sessions`);
  },
  createScoutingSession(cropCycleId: UUID, payload: ScoutingSessionCreate): Promise<ScoutingSessionResponse> {
    return useMock
      ? mockApi.createScoutingSession(cropCycleId, payload)
      : apiRequest<ScoutingSessionResponse>(`/v2/crop-cycles/${cropCycleId}/scouting-sessions`, {
          method: 'POST',
          headers: idempotencyHeaders('scouting-session'),
          body: jsonBody(payload),
        });
  },
  listObservations(sessionId: UUID): Promise<ScoutingObservationResponse[]> {
    return useMock
      ? mockApi.listObservations(sessionId)
      : apiRequest<ScoutingObservationResponse[]>(`/v2/scouting-sessions/${sessionId}/observations`);
  },
  createObservation(sessionId: UUID, payload: ScoutingObservationCreate): Promise<ScoutingObservationResponse> {
    return useMock
      ? mockApi.createObservation(sessionId, payload)
      : apiRequest<ScoutingObservationResponse>(`/v2/scouting-sessions/${sessionId}/observations`, {
          method: 'POST',
          headers: idempotencyHeaders('scouting-observation'),
          body: jsonBody(payload),
        });
  },

  listCrops(): Promise<CatalogCrop[]> {
    return useMock ? mockApi.listCrops() : apiRequest<CatalogCrop[]>('/v2/catalog/crops');
  },
  listCompanies(): Promise<CatalogCompany[]> {
    return useMock ? mockApi.listCompanies() : apiRequest<CatalogCompany[]>('/v2/catalog/companies');
  },
  listCultivars(cropId?: UUID, query?: string): Promise<CatalogCultivar[]> {
    return useMock
      ? mockApi.listCultivars(cropId)
      : apiRequest<CatalogCultivar[]>(`/v2/catalog/cultivars${queryString({ crop_id: cropId, q: query })}`);
  },
  listTechnologyStacks(cropId?: UUID, cultivarId?: UUID): Promise<TechnologyStack[]> {
    return useMock
      ? mockApi.listTechnologyStacks()
      : apiRequest<TechnologyStack[]>(
          `/v2/catalog/technology-stacks${queryString({ crop_id: cropId, cultivar_id: cultivarId })}`,
        );
  },
  listTargets(category?: string, query?: string): Promise<BiologicalTarget[]> {
    return useMock
      ? mockApi.listTargets(category)
      : apiRequest<BiologicalTarget[]>(
          `/v2/catalog/biological-targets${queryString({ category, q: query, limit: 200 })}`,
        );
  },
  listCropStages(cropId?: UUID): Promise<CropStage[]> {
    return useMock
      ? mockApi.listCropStages(cropId)
      : apiRequest<CropStage[]>(`/v2/catalog/crop-stages${queryString({ crop_id: cropId })}`);
  },
  listSamplingMethods(category?: string): Promise<SamplingMethod[]> {
    return useMock
      ? mockApi.listSamplingMethods()
      : apiRequest<SamplingMethod[]>(`/v2/catalog/sampling-methods${queryString({ target_category: category })}`);
  },
  listMonitoringMetrics(category?: string): Promise<MonitoringMetric[]> {
    return useMock
      ? mockApi.listMonitoringMetrics()
      : apiRequest<MonitoringMetric[]>(`/v2/catalog/monitoring-metrics${queryString({ target_category: category })}`);
  },
  listActiveIngredients(query?: string): Promise<ActiveIngredient[]> {
    return useMock
      ? mockApi.listActiveIngredients()
      : apiRequest<ActiveIngredient[]>(`/v2/catalog/active-ingredients${queryString({ q: query, limit: 200 })}`);
  },

  getStageGuide(cropId?: UUID): Promise<StageGuideStage[]> {
    return useMock
      ? mockApi.getStageGuide()
      : apiRequest<StageGuideStage[]>(`/v2/education/stage-guide${queryString({ crop_id: cropId })}`);
  },
  getTargetDetail(id: UUID, cropId?: UUID): Promise<TargetDetail> {
    return useMock
      ? mockApi.getTargetDetail(id)
      : apiRequest<TargetDetail>(`/v2/education/targets/${id}${queryString({ crop_id: cropId })}`);
  },
  getArticle(slug: string): Promise<KnowledgeArticle> {
    return useMock
      ? mockApi.getArticle(slug)
      : apiRequest<KnowledgeArticle>(`/v2/education/articles/${encodeURIComponent(slug)}`);
  },

  listStewardshipPrograms(stackId: UUID): Promise<StewardshipProgram[]> {
    return useMock
      ? mockApi.listStewardshipPrograms(stackId)
      : apiRequest<StewardshipProgram[]>(`/v2/catalog/technology-stacks/${stackId}/stewardship-programs`);
  },
  listStewardshipPlans(cycleId: UUID): Promise<StewardshipPlan[]> {
    return useMock
      ? mockApi.listStewardshipPlans(cycleId)
      : apiRequest<StewardshipPlan[]>(`/v2/crop-cycles/${cycleId}/stewardship-plans`);
  },
  createStewardshipPlan(
    cycleId: UUID,
    payload: { technology_stack_id: UUID; stewardship_program_revision_id: UUID; summary?: Record<string, unknown> },
  ): Promise<StewardshipPlan> {
    return useMock
      ? mockApi.createStewardshipPlan(cycleId, payload.technology_stack_id)
      : apiRequest<StewardshipPlan>(`/v2/crop-cycles/${cycleId}/stewardship-plans`, {
          method: 'POST',
          headers: idempotencyHeaders('stewardship-plan'),
          body: jsonBody(payload),
        });
  },
  addRefugeArea(
    planId: UUID,
    payload: {
      refuge_type: string;
      declared_area_ha?: number | null;
      geometry: FieldBoundaryInput;
      notes_i18n?: Record<string, string> | null;
    },
  ): Promise<StewardshipPlan> {
    return useMock
      ? mockApi.addRefugeArea(planId)
      : apiRequest<StewardshipPlan>(`/v2/stewardship-plans/${planId}/refuge-areas`, {
          method: 'POST',
          headers: idempotencyHeaders('refuge-area'),
          body: jsonBody(payload),
        });
  },
  refreshStewardshipMetrics(planId: UUID): Promise<StewardshipPlan> {
    return useMock
      ? mockApi.refreshStewardshipMetrics(planId)
      : apiRequest<StewardshipPlan>(`/v2/stewardship-plans/${planId}/refresh-metrics`, { method: 'POST' });
  },

  submitAssessment(cycleId: UUID, payload: AssessmentCreate): Promise<AssessmentAccepted> {
    return useMock
      ? mockApi.submitAssessment(cycleId, payload)
      : apiRequest<AssessmentAccepted>(`/v2/crop-cycles/${cycleId}/application-assessments`, {
          method: 'POST',
          headers: idempotencyHeaders('assessment'),
          body: jsonBody(payload),
        });
  },
  getAssessmentStatus(id: UUID): Promise<AssessmentStatus> {
    return useMock
      ? mockApi.getAssessmentStatus(id)
      : apiRequest<AssessmentStatus>(`/v2/application-assessments/${id}/status`);
  },
  getAssessment(id: UUID): Promise<AssessmentDetail> {
    return useMock ? mockApi.getAssessment(id) : apiRequest<AssessmentDetail>(`/v2/application-assessments/${id}`);
  },
};

export { mockApi };
