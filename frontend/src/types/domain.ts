export type UUID = string;
export type I18nText = Record<string, string>;

export interface GuestSession {
  access_token: string;
  token_type: string;
  expires_at: string;
  organization_id: UUID;
  user_id: UUID;
}

export interface GeoJsonGeometry {
  type: 'Polygon' | 'MultiPolygon' | 'Point';
  coordinates: unknown;
}

export interface FieldBoundaryInput {
  geometry: GeoJsonGeometry;
  source?: 'DRAWN' | 'IMPORTED_GEOJSON' | 'IMPORTED_SHAPEFILE' | 'GNSS' | 'EXTERNAL_PROVIDER' | 'SYSTEM_DERIVED' | 'OTHER';
  source_metadata?: Record<string, unknown>;
}

export interface FieldCreate {
  name: string;
  external_code?: string | null;
  jurisdiction_code?: string;
  timezone?: string;
  declared_area_ha?: number | null;
  description_i18n?: I18nText | null;
  metadata?: Record<string, unknown>;
  boundary?: FieldBoundaryInput | null;
}

export interface FieldResponse {
  id: UUID;
  name: string;
  external_code?: string | null;
  jurisdiction_code: string;
  timezone: string;
  registration_status: string;
  description_i18n?: I18nText | null;
  metadata?: Record<string, unknown>;
  declared_area_ha?: number | null;
  calculated_area_ha?: number | null;
  boundary_id?: UUID | null;
  boundary_geojson?: GeoJsonGeometry | null;
  current_crop_cycle_id?: UUID | null;
  current_crop_id?: UUID | null;
  current_cultivar_id?: UUID | null;
  current_technology_stack_id?: UUID | null;
  current_season_code?: string | null;
  current_cycle_status?: string | null;
}

export interface CropCycleCreate {
  field_id: UUID;
  crop_id: UUID;
  cultivar_id?: UUID | null;
  technology_stack_id?: UUID | null;
  season_code: string;
  status?: 'DRAFT' | 'PLANNED' | 'ACTIVE' | 'HARVESTED' | 'CANCELED' | 'ARCHIVED';
  planting_date?: string | null;
  emergence_at?: string | null;
  harvest_date?: string | null;
  timezone?: string;
  planned_population_ha?: number | null;
  row_spacing_m?: number | null;
  irrigated?: boolean | null;
  notes_i18n?: I18nText | null;
  planting_area?: FieldBoundaryInput | null;
}

export interface CropCycleResponse {
  id: UUID;
  field_id: UUID;
  crop_id: UUID;
  cultivar_id?: UUID | null;
  technology_stack_id?: UUID | null;
  season_code: string;
  status: string;
  planting_date?: string | null;
  emergence_at?: string | null;
  harvest_date?: string | null;
  timezone: string;
  cultivar_verification: string;
  stack_verification: string;
  dae?: number | null;
}

export interface ScoutingSessionCreate {
  started_at: string;
  status?: 'DRAFT' | 'IN_PROGRESS' | 'COMPLETED' | 'CANCELED';
  completed_at?: string | null;
  method_summary?: Record<string, unknown>;
  weather_snapshot?: Record<string, unknown> | null;
  notes_i18n?: I18nText | null;
}

export interface ScoutingSessionResponse {
  id: UUID;
  crop_cycle_id: UUID;
  status: string;
  started_at: string;
  completed_at?: string | null;
  observation_count: number;
  detected_count: number;
}

export interface ObservationMeasurementCreate {
  monitoring_metric_id: UUID;
  numeric_value?: number | null;
  integer_value?: number | null;
  boolean_value?: boolean | null;
  ordinal_value?: string | null;
  sample_count?: number | null;
  metadata?: Record<string, unknown>;
}

export interface ScoutingObservationCreate {
  biological_target_id: UUID;
  sampling_method_id?: UUID | null;
  observation_state?: 'DETECTED' | 'NOT_DETECTED' | 'RESOLVED' | 'UNKNOWN';
  observed_at: string;
  longitude?: number | null;
  latitude?: number | null;
  evidence_metadata?: Record<string, unknown>;
  notes_i18n?: I18nText | null;
  measurements?: ObservationMeasurementCreate[];
}

export interface ScoutingObservationResponse {
  id: UUID;
  scouting_session_id: UUID;
  biological_target_id: UUID;
  sampling_method_id?: UUID | null;
  observation_state: string;
  observed_at: string;
  point_geojson?: GeoJsonGeometry | null;
  evidence_metadata: Record<string, unknown>;
  notes_i18n?: I18nText | null;
  measurements: ObservationMeasurementCreate[];
}

export interface CatalogCrop {
  id: UUID;
  code: string;
  scientific_name?: string | null;
  names_i18n?: I18nText | null;
  descriptions_i18n?: I18nText | null;
}

export interface CatalogCompany {
  id: UUID;
  canonical_name: string;
  country_code?: string | null;
  trade_names_i18n?: I18nText | null;
}

export interface CatalogCultivar {
  id: UUID;
  crop_id: UUID;
  canonical_denomination: string;
  internal_code?: string | null;
  descriptions_i18n?: I18nText | null;
  maturity_group?: string | null;
  cycle_days_min?: number | null;
  cycle_days_max?: number | null;
  verification_status?: string | null;
  company_names?: string[];
}

export interface TechnologyStack {
  id: UUID;
  code: string;
  names_i18n?: I18nText | null;
  descriptions_i18n?: I18nText | null;
  stewardship_summary_i18n?: I18nText | null;
  owner_company_id?: UUID | null;
  owner_company_name?: string | null;
  traits?: Array<Record<string, unknown>>;
}

export interface BiologicalTarget {
  id: UUID;
  category: string;
  scientific_name?: string | null;
  canonical_code: string;
  common_names_i18n?: I18nText | null;
  descriptions_i18n?: I18nText | null;
  identification_i18n?: I18nText | null;
  symptoms_i18n?: I18nText | null;
  damage_i18n?: I18nText | null;
}

export interface CropStage {
  id: UUID;
  crop_id: UUID;
  code: string;
  display_order: number;
  names_i18n?: I18nText | null;
  descriptions_i18n?: I18nText | null;
  dae_start?: number | null;
  dae_end?: number | null;
}

export interface SamplingMethod {
  id: UUID;
  code: string;
  names_i18n?: I18nText | null;
  descriptions_i18n?: I18nText | null;
}

export interface MonitoringMetric {
  id: UUID;
  code: string;
  value_type: string;
  unit_code?: string | null;
  names_i18n?: I18nText | null;
}

export interface ActiveIngredient {
  id: UUID;
  canonical_name: string;
  ingredient_kind: string;
  display_names_i18n?: I18nText | null;
  descriptions_i18n?: I18nText | null;
  chemical_group_i18n?: I18nText | null;
}

export interface StageGuideTarget {
  card_id: UUID;
  biological_target_id: UUID;
  target_category: string;
  scientific_name?: string | null;
  canonical_code: string;
  common_names_i18n: I18nText;
  identification_i18n?: I18nText | null;
  symptoms_i18n?: I18nText | null;
  damage_i18n?: I18nText | null;
  target_window_type: string;
  prominence_rank: number;
  headline_i18n?: I18nText | null;
  guidance_i18n?: I18nText | null;
  article_slug?: string | null;
  hero_media_url?: string | null;
  hero_thumbnail_url?: string | null;
  hero_alt_text_i18n?: I18nText | null;
}

export interface StageGuideStage {
  crop_stage_id: UUID;
  stage_code: string;
  display_order: number;
  names_i18n: I18nText;
  descriptions_i18n?: I18nText | null;
  dae_start?: number | null;
  dae_end?: number | null;
  targets: StageGuideTarget[];
}

export interface TargetDetail extends BiologicalTarget {
  lifecycle_i18n?: I18nText | null;
  taxonomy_metadata: Record<string, unknown>;
  media: Array<Record<string, unknown>>;
  articles: KnowledgeArticle[];
  control_options: Array<Record<string, unknown>>;
}

export interface KnowledgeArticle {
  id: UUID;
  slug: string;
  article_type: string;
  titles_i18n: I18nText;
  summaries_i18n?: I18nText | null;
  body_i18n?: I18nText | null;
  sections?: Array<Record<string, unknown>>;
  media?: Array<Record<string, unknown>>;
}

export interface StewardshipProgram {
  stewardship_program_revision_id: UUID;
  stewardship_program_id?: UUID;
  code?: string;
  names_i18n?: I18nText | null;
  descriptions_i18n?: I18nText | null;
  is_mandatory?: boolean;
  valid_from?: string | null;
  valid_until?: string | null;
}

export interface StewardshipPlan {
  stewardship_plan_id: UUID;
  crop_cycle_id: UUID;
  technology_stack_id: UUID;
  status: string;
  refuge_percentage?: number | null;
  minimum_distance_m?: number | null;
  spatial_status?: string | null;
}

export interface AssessmentCreate {
  biological_target_id: UUID;
  scouting_observation_id?: UUID | null;
  application_mode?: string | null;
  planned_at?: string | null;
  requested_candidates?: Array<Record<string, unknown>>;
  requested_mixtures?: Array<Record<string, unknown>>;
  weather_snapshot?: Record<string, unknown> | null;
  notes?: string | null;
}

export interface AssessmentAccepted {
  assessment_id: UUID;
  job_id: UUID;
  status: 'QUEUED';
  status_url: string;
  replayed: boolean;
}

export interface AssessmentStatus {
  assessment_id: UUID;
  crop_cycle_id: UUID;
  biological_target_id: UUID;
  status: string;
  final_decision?: string | null;
  decision_summary_i18n?: I18nText | null;
  job_id?: UUID | null;
  job_status?: string | null;
  failure_code?: string | null;
  failure_message?: string | null;
  created_at: string;
  completed_at?: string | null;
}

export interface CandidateCheck {
  check_code: string;
  status: string;
  severity: string;
  rule_effect?: string | null;
  is_blocking: boolean;
  message_i18n: I18nText;
  details: Record<string, unknown>;
}

export interface AssessmentCandidate {
  candidate_id: UUID;
  sequence_no: number;
  candidate_type: string;
  active_ingredient_id?: UUID | null;
  biological_agent_id?: UUID | null;
  control_action_id?: UUID | null;
  application_mode?: string | null;
  decision?: string | null;
  score?: number | null;
  summary_i18n?: I18nText | null;
  checks: CandidateCheck[];
}

export interface AssessmentDetail extends AssessmentStatus {
  request_payload: Record<string, unknown>;
  normalized_input?: Record<string, unknown> | null;
  result_document?: Record<string, unknown> | null;
  candidates: AssessmentCandidate[];
}

export interface DashboardAlert {
  id: string;
  severity: 'critical' | 'warning' | 'info' | 'success';
  title: string;
  description: string;
  actionLabel?: string;
  to?: string;
}
