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

const STORAGE_KEY = 'agrisentry-demo-db-v5b';
const COTTON_ID = '54000000-0000-4000-8000-000000000001';
const FIELD_ID = '5d000000-0000-4000-8000-000000000001';
const FIELD_ID_2 = '5d000000-0000-4000-8000-000000000002';
const CYCLE_ID = '5e000000-0000-4000-8000-000000000001';
const CYCLE_ID_2 = '5e000000-0000-4000-8000-000000000002';
const STACK_ID = '58000000-0000-4000-8000-000000000001';
const SESSION_ID = '5f000000-0000-4000-8000-000000000001';

const targetIds = {
  palmeri: '5a000000-0000-4000-8000-000000000001',
  picão: '5a000000-0000-4000-8000-000000000002',
  capimPéGalinha: '5a000000-0000-4000-8000-000000000003',
  buva: '5a000000-0000-4000-8000-000000000004',
  bicudo: '5a000000-0000-4000-8000-000000000007',
  lagarta: '5a000000-0000-4000-8000-000000000008',
  mancha: '5a000000-0000-4000-8000-000000000009',
  nematoide: '5a000000-0000-4000-8000-000000000010',
} as const;

interface MockDatabase {
  fields: FieldResponse[];
  cycles: CropCycleResponse[];
  sessions: ScoutingSessionResponse[];
  observations: ScoutingObservationResponse[];
  assessments: AssessmentDetail[];
  stewardshipPlans: StewardshipPlan[];
}

const crops: CatalogCrop[] = [
  {
    id: COTTON_ID,
    code: 'COTTON',
    scientific_name: 'Gossypium hirsutum',
    names_i18n: { 'pt-BR': 'Algodão', en: 'Cotton' },
    descriptions_i18n: {
      'pt-BR': 'Cultura central do AgriSentry - Cotton.',
      en: 'Main crop in AgriSentry - Cotton.',
    },
  },
];

const companies: CatalogCompany[] = [
  {
    id: '55000000-0000-4000-8000-000000000001',
    canonical_name: 'AgriSentry Seeds Demo',
    country_code: 'BR',
    trade_names_i18n: { 'pt-BR': 'Empresa demonstrativa', en: 'Demo company' },
  },
];

const cultivars: CatalogCultivar[] = [
  {
    id: '56000000-0000-4000-8000-000000000001',
    crop_id: COTTON_ID,
    canonical_denomination: 'ASC DEMO CONV 100',
    internal_code: 'ASC-DEMO-CONV-100',
    descriptions_i18n: { 'pt-BR': 'Cultivar convencional demonstrativa.' },
    maturity_group: 'DEMO',
    cycle_days_min: 100,
    cycle_days_max: 140,
    verification_status: 'PUBLISHED',
    company_names: ['AgriSentry Seeds Demo'],
  },
  {
    id: '56000000-0000-4000-8000-000000000002',
    crop_id: COTTON_ID,
    canonical_denomination: 'ASC DEMO TECH 200',
    internal_code: 'ASC-DEMO-TECH-200',
    descriptions_i18n: { 'pt-BR': 'Cultivar biotecnológica demonstrativa.' },
    maturity_group: 'DEMO',
    cycle_days_min: 100,
    cycle_days_max: 140,
    verification_status: 'PUBLISHED',
    company_names: ['AgriSentry Seeds Demo'],
  },
];

const technologyStacks: TechnologyStack[] = [
  {
    id: STACK_ID,
    code: 'ASC_DEMO_STACK_HT_IP',
    names_i18n: { 'pt-BR': 'Stack demonstrativo HT + IP', en: 'Demo HT + IP stack' },
    descriptions_i18n: {
      'pt-BR': 'Pacote fictício para demonstrar seleção, auditoria e stewardship.',
    },
    stewardship_summary_i18n: {
      'pt-BR': 'Plano de stewardship demonstrativo pendente de configuração espacial.',
    },
    owner_company_id: companies[0]!.id,
    owner_company_name: companies[0]!.canonical_name,
    traits: [
      { code: 'DEMO_HT_A', category: 'HERBICIDE_TOLERANCE' },
      { code: 'DEMO_IP_B', category: 'INSECT_PROTECTION' },
    ],
  },
];

const targets: BiologicalTarget[] = [
  {
    id: targetIds.palmeri,
    category: 'WEED',
    scientific_name: 'Amaranthus palmeri',
    canonical_code: 'AMAPA',
    common_names_i18n: { 'pt-BR': 'Caruru-palmeri', en: 'Palmer amaranth' },
    descriptions_i18n: { 'pt-BR': 'Planta daninha de crescimento rápido e alta competitividade.' },
    identification_i18n: { 'pt-BR': 'Observe pecíolos longos, caule liso e rápido alongamento.' },
    damage_i18n: { 'pt-BR': 'Compete por água, luz e nutrientes e pode dificultar a colheita.' },
  },
  {
    id: targetIds.picão,
    category: 'WEED',
    scientific_name: 'Bidens pilosa',
    canonical_code: 'BIDPI',
    common_names_i18n: { 'pt-BR': 'Picão-preto', en: 'Black-jack' },
    descriptions_i18n: { 'pt-BR': 'Planta daninha frequente em áreas agrícolas.' },
  },
  {
    id: targetIds.capimPéGalinha,
    category: 'WEED',
    scientific_name: 'Eleusine indica',
    canonical_code: 'ELEIN',
    common_names_i18n: { 'pt-BR': 'Capim-pé-de-galinha', en: 'Goosegrass' },
    descriptions_i18n: { 'pt-BR': 'Gramínea anual com inflorescência digitada.' },
  },
  {
    id: targetIds.buva,
    category: 'WEED',
    scientific_name: 'Conyza spp.',
    canonical_code: 'CONYZ',
    common_names_i18n: { 'pt-BR': 'Buva', en: 'Horseweed' },
    descriptions_i18n: { 'pt-BR': 'Complexo de espécies que exige identificação e histórico de manejo.' },
  },
  {
    id: targetIds.bicudo,
    category: 'INSECT',
    scientific_name: 'Anthonomus grandis',
    canonical_code: 'ANTHGR',
    common_names_i18n: { 'pt-BR': 'Bicudo-do-algodoeiro', en: 'Cotton boll weevil' },
    identification_i18n: { 'pt-BR': 'Adulto pequeno com rostro alongado; danos em botões florais.' },
    damage_i18n: { 'pt-BR': 'Perfura estruturas reprodutivas e pode causar queda de botões.' },
  },
  {
    id: targetIds.lagarta,
    category: 'INSECT',
    scientific_name: 'Spodoptera frugiperda',
    canonical_code: 'SPODFR',
    common_names_i18n: { 'pt-BR': 'Lagarta-do-cartucho', en: 'Fall armyworm' },
    identification_i18n: { 'pt-BR': 'Observe a marca em Y invertido na cápsula cefálica.' },
  },
  {
    id: targetIds.mancha,
    category: 'DISEASE',
    scientific_name: null,
    canonical_code: 'DEMO_LEAF_SPOT',
    common_names_i18n: { 'pt-BR': 'Mancha foliar demonstrativa', en: 'Demo leaf spot' },
    symptoms_i18n: { 'pt-BR': 'Lesões foliares devem ser registradas por incidência e severidade.' },
  },
  {
    id: targetIds.nematoide,
    category: 'NEMATODE',
    scientific_name: 'Meloidogyne incognita',
    canonical_code: 'MELGIN',
    common_names_i18n: { 'pt-BR': 'Nematoide-das-galhas', en: 'Root-knot nematode' },
    symptoms_i18n: { 'pt-BR': 'Reboleiras, redução de vigor e galhas nas raízes.' },
  },
];

const cropStages: CropStage[] = [
  {
    id: '59000000-0000-4000-8000-000000000001',
    crop_id: COTTON_ID,
    code: 'V',
    display_order: 1,
    names_i18n: { 'pt-BR': 'Vegetativo', en: 'Vegetative' },
    descriptions_i18n: { 'pt-BR': 'Estabelecimento e desenvolvimento vegetativo inicial.' },
    dae_start: 0,
    dae_end: 25,
  },
  {
    id: '59000000-0000-4000-8000-000000000002',
    crop_id: COTTON_ID,
    code: 'B',
    display_order: 2,
    names_i18n: { 'pt-BR': 'Botão floral', en: 'Square' },
    descriptions_i18n: { 'pt-BR': 'Formação e retenção dos primeiros botões florais.' },
    dae_start: 26,
    dae_end: 55,
  },
  {
    id: '59000000-0000-4000-8000-000000000003',
    crop_id: COTTON_ID,
    code: 'F',
    display_order: 3,
    names_i18n: { 'pt-BR': 'Florescimento', en: 'Flowering' },
    descriptions_i18n: { 'pt-BR': 'Florescimento, pegamento e enchimento inicial.' },
    dae_start: 56,
    dae_end: 100,
  },
  {
    id: '59000000-0000-4000-8000-000000000004',
    crop_id: COTTON_ID,
    code: 'C',
    display_order: 4,
    names_i18n: { 'pt-BR': 'Capulhos e colheita', en: 'Bolls and harvest' },
    descriptions_i18n: { 'pt-BR': 'Maturação, abertura de capulhos e preparo da colheita.' },
    dae_start: 101,
    dae_end: 180,
  },
];

const stageGuide: StageGuideStage[] = cropStages.map((stage) => ({
  crop_stage_id: stage.id,
  stage_code: stage.code,
  display_order: stage.display_order,
  names_i18n: stage.names_i18n ?? {},
  descriptions_i18n: stage.descriptions_i18n,
  dae_start: stage.dae_start,
  dae_end: stage.dae_end,
  targets:
    stage.code === 'V'
      ? [
          makeStageTarget(targets[0]!, 99, 'CRITICAL_CONTROL', 'Intervenha cedo no banco de sementes'),
          makeStageTarget(targets[2]!, 92, 'MONITORING', 'Mapeie escapes e reboleiras'),
          makeStageTarget(targets[5]!, 80, 'MONITORING', 'Monitore danos iniciais'),
          makeStageTarget(targets[7]!, 70, 'MONITORING', 'Diagnóstico começa pela amostragem'),
        ]
      : stage.code === 'B'
        ? [
            makeStageTarget(targets[4]!, 98, 'MONITORING', 'Atenção às estruturas reprodutivas'),
            makeStageTarget(targets[0]!, 75, 'OCCURRENCE', 'Evite competição na transição reprodutiva'),
          ]
        : stage.code === 'F'
          ? [
              makeStageTarget(targets[6]!, 85, 'DAMAGE_RISK', 'Registre severidade e evolução'),
              makeStageTarget(targets[4]!, 82, 'MONITORING', 'Proteja estruturas reprodutivas com decisão auditada'),
            ]
          : [
              makeStageTarget(targets[3]!, 75, 'EDUCATIONAL', 'Evite interferência na colheita'),
              makeStageTarget(targets[6]!, 66, 'MONITORING', 'Registre a evolução até a maturação'),
            ],
}));

function makeStageTarget(
  target: BiologicalTarget,
  prominence: number,
  window: string,
  headline: string,
) {
  return {
    card_id: crypto.randomUUID(),
    biological_target_id: target.id,
    target_category: target.category,
    scientific_name: target.scientific_name,
    canonical_code: target.canonical_code,
    common_names_i18n: target.common_names_i18n ?? {},
    identification_i18n: target.identification_i18n,
    symptoms_i18n: target.symptoms_i18n,
    damage_i18n: target.damage_i18n,
    target_window_type: window,
    prominence_rank: prominence,
    headline_i18n: { 'pt-BR': headline },
    guidance_i18n: {
      'pt-BR': 'Combine identificação, monitoramento e histórico antes de qualquer intervenção.',
    },
    article_slug: `guia-${target.canonical_code.toLowerCase()}`,
  };
}

const samplingMethods: SamplingMethod[] = [
  {
    id: '5b000000-0000-4000-8000-000000000001',
    code: 'DEMO_ZIGZAG_FIELD_WALK',
    names_i18n: { 'pt-BR': 'Caminhamento em zigue-zague' },
    descriptions_i18n: { 'pt-BR': 'Método demonstrativo para distribuir pontos no talhão.' },
  },
];

const monitoringMetrics: MonitoringMetric[] = [
  {
    id: '5c000000-0000-4000-8000-000000000001',
    code: 'PLANTS_PER_SQUARE_METER',
    value_type: 'NUMERIC',
    unit_code: 'plants/m2',
    names_i18n: { 'pt-BR': 'Plantas por metro quadrado' },
  },
  {
    id: '5c000000-0000-4000-8000-000000000002',
    code: 'PERCENT_ATTACKED_STRUCTURES',
    value_type: 'NUMERIC',
    unit_code: '%',
    names_i18n: { 'pt-BR': 'Estruturas atacadas' },
  },
];

const activeIngredients: ActiveIngredient[] = [
  {
    id: '70000000-0000-4000-8000-000000000001',
    canonical_name: 'Ingrediente demonstrativo A',
    ingredient_kind: 'HERBICIDE',
    display_names_i18n: { 'pt-BR': 'Ingrediente demonstrativo A' },
    chemical_group_i18n: { 'pt-BR': 'Grupo demonstrativo — sem uso agronômico real' },
  },
  {
    id: '70000000-0000-4000-8000-000000000002',
    canonical_name: 'Agente biológico demonstrativo B',
    ingredient_kind: 'BIOLOGICAL',
    display_names_i18n: { 'pt-BR': 'Agente biológico demonstrativo B' },
    descriptions_i18n: { 'pt-BR': 'Registro fictício usado apenas na interface demonstrativa.' },
  },
];

const articles: KnowledgeArticle[] = targets.slice(0, 6).map((target, index) => ({
  id: `60000000-0000-4000-8000-${String(index + 1).padStart(12, '0')}`,
  slug: `guia-${target.canonical_code.toLowerCase()}`,
  article_type: 'TARGET_GUIDE',
  titles_i18n: { 'pt-BR': `Guia de identificação: ${target.common_names_i18n?.['pt-BR'] ?? target.canonical_code}` },
  summaries_i18n: { 'pt-BR': 'Material demonstrativo para identificação, monitoramento e manejo integrado.' },
  body_i18n: {
    'pt-BR': 'Confirme a identificação em campo, registre evidências e cruze o resultado com estádio, cultivar, tecnologia, histórico e regras técnicas publicadas.',
  },
  sections: [
    { title: 'Identificação', body: target.identification_i18n?.['pt-BR'] ?? 'Use características morfológicas e registro fotográfico.' },
    { title: 'Monitoramento', body: 'Escolha método e métrica adequados e mantenha o histórico por talhão.' },
    { title: 'Manejo integrado', body: 'Priorize prevenção, controle cultural, físico, biológico e químico auditado quando aplicável.' },
  ],
  media: [],
}));

const stewardshipPrograms: StewardshipProgram[] = [
  {
    stewardship_program_revision_id: '72000000-0000-4000-8000-000000000001',
    stewardship_program_id: '71000000-0000-4000-8000-000000000001',
    code: 'DEMO_MRI_PROGRAM',
    names_i18n: { 'pt-BR': 'Programa MRI demonstrativo' },
    descriptions_i18n: { 'pt-BR': 'Programa fictício para exercitar planejamento espacial de refúgio.' },
    is_mandatory: true,
  },
];

function initialDatabase(): MockDatabase {
  return {
    fields: [
      {
        id: FIELD_ID,
        name: 'Talhão Horizonte — Demo',
        external_code: 'TALHAO-DEMO-01',
        jurisdiction_code: 'BR',
        timezone: 'America/Sao_Paulo',
        registration_status: 'ACTIVE',
        description_i18n: { 'pt-BR': 'Talhão demonstrativo para a vitrine do AgriSentry.' },
        metadata: { demonstration_only: true },
        declared_area_ha: 52.5,
        calculated_area_ha: 52.1,
        boundary_id: '5d100000-0000-4000-8000-000000000001',
        boundary_geojson: {
          type: 'Polygon',
          coordinates: [[[-45, -15], [-44.995, -15], [-44.994, -14.997], [-44.997, -14.994], [-45.001, -14.996], [-45, -15]]],
        },
        current_crop_cycle_id: CYCLE_ID,
        current_crop_id: COTTON_ID,
        current_cultivar_id: cultivars[1]!.id,
        current_technology_stack_id: STACK_ID,
        current_season_code: '2026/27-DEMO',
        current_cycle_status: 'ACTIVE',
      },
      {
        id: FIELD_ID_2,
        name: 'Talhão Veredas',
        external_code: 'TV-02',
        jurisdiction_code: 'BR',
        timezone: 'America/Sao_Paulo',
        registration_status: 'ACTIVE',
        description_i18n: { 'pt-BR': 'Área em planejamento para a próxima safra.' },
        metadata: { demonstration_only: true },
        declared_area_ha: 34.8,
        calculated_area_ha: 34.4,
        boundary_id: '5d100000-0000-4000-8000-000000000002',
        boundary_geojson: {
          type: 'Polygon',
          coordinates: [[[-45.02, -15.01], [-45.014, -15.011], [-45.012, -15.005], [-45.018, -15.003], [-45.02, -15.01]]],
        },
        current_crop_cycle_id: CYCLE_ID_2,
        current_crop_id: COTTON_ID,
        current_cultivar_id: cultivars[0]!.id,
        current_technology_stack_id: null,
        current_season_code: '2026/27-DEMO',
        current_cycle_status: 'PLANNED',
      },
    ],
    cycles: [
      {
        id: CYCLE_ID,
        field_id: FIELD_ID,
        crop_id: COTTON_ID,
        cultivar_id: cultivars[1]!.id,
        technology_stack_id: STACK_ID,
        season_code: '2026/27-DEMO',
        status: 'ACTIVE',
        planting_date: isoDate(-35),
        emergence_at: isoDateTime(-30),
        timezone: 'America/Sao_Paulo',
        cultivar_verification: 'VERIFIED',
        stack_verification: 'VERIFIED',
        dae: 30,
      },
      {
        id: CYCLE_ID_2,
        field_id: FIELD_ID_2,
        crop_id: COTTON_ID,
        cultivar_id: cultivars[0]!.id,
        technology_stack_id: null,
        season_code: '2026/27-DEMO',
        status: 'PLANNED',
        planting_date: isoDate(18),
        emergence_at: null,
        timezone: 'America/Sao_Paulo',
        cultivar_verification: 'VERIFIED',
        stack_verification: 'NOT_APPLICABLE',
        dae: null,
      },
    ],
    sessions: [
      {
        id: SESSION_ID,
        crop_cycle_id: CYCLE_ID,
        status: 'COMPLETED',
        started_at: isoDateTime(-1, -2),
        completed_at: isoDateTime(-1),
        observation_count: 2,
        detected_count: 1,
      },
    ],
    observations: [
      {
        id: '5f100000-0000-4000-8000-000000000001',
        scouting_session_id: SESSION_ID,
        biological_target_id: targetIds.palmeri,
        sampling_method_id: samplingMethods[0]!.id,
        observation_state: 'DETECTED',
        observed_at: isoDateTime(-1, -1),
        point_geojson: { type: 'Point', coordinates: [-44.9975, -14.9975] },
        evidence_metadata: { confidence: 'DEMO', photo_pending: true },
        notes_i18n: { 'pt-BR': 'Reboleira localizada na borda norte.' },
        measurements: [{ monitoring_metric_id: monitoringMetrics[0]!.id, numeric_value: 4, sample_count: 10 }],
      },
      {
        id: '5f100000-0000-4000-8000-000000000002',
        scouting_session_id: SESSION_ID,
        biological_target_id: targetIds.bicudo,
        sampling_method_id: samplingMethods[0]!.id,
        observation_state: 'NOT_DETECTED',
        observed_at: isoDateTime(-1),
        point_geojson: { type: 'Point', coordinates: [-44.9965, -14.9965] },
        evidence_metadata: { confidence: 'DEMO' },
        notes_i18n: { 'pt-BR': 'Sem detecção na amostragem demonstrativa.' },
        measurements: [],
      },
    ],
    assessments: [],
    stewardshipPlans: [
      {
        stewardship_plan_id: '73000000-0000-4000-8000-000000000001',
        crop_cycle_id: CYCLE_ID,
        technology_stack_id: STACK_ID,
        status: 'NON_COMPLIANT',
        refuge_percentage: 12,
        minimum_distance_m: 690,
        spatial_status: 'CALCULATED',
      },
    ],
  };
}

function isoDate(days: number): string {
  const date = new Date();
  date.setDate(date.getDate() + days);
  return date.toISOString().slice(0, 10);
}

function isoDateTime(days: number, hours = 0): string {
  const date = new Date();
  date.setDate(date.getDate() + days);
  date.setHours(date.getHours() + hours);
  return date.toISOString();
}

function loadDatabase(): MockDatabase {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    return raw ? (JSON.parse(raw) as MockDatabase) : initialDatabase();
  } catch {
    return initialDatabase();
  }
}

function saveDatabase(database: MockDatabase): void {
  localStorage.setItem(STORAGE_KEY, JSON.stringify(database));
}

function wait<T>(value: T, delay = 140): Promise<T> {
  return new Promise((resolve) => window.setTimeout(() => resolve(structuredClone(value)), delay));
}

function findTarget(id: UUID): BiologicalTarget {
  const target = targets.find((item) => item.id === id);
  if (!target) throw new Error('Alvo não encontrado no modo demonstração.');
  return target;
}

export const mockApi = {
  async guestLogin(): Promise<GuestSession> {
    return wait({
      access_token: 'demo.mock.token',
      token_type: 'bearer',
      expires_at: isoDateTime(1),
      organization_id: 'b2222222-2222-4222-8222-222222222222',
      user_id: 'a1111111-1111-4111-8111-111111111111',
    });
  },

  async listFields(): Promise<FieldResponse[]> {
    return wait(loadDatabase().fields);
  },

  async getField(id: UUID): Promise<FieldResponse> {
    const field = loadDatabase().fields.find((item) => item.id === id);
    if (!field) throw new Error('Talhão não encontrado.');
    return wait(field);
  },

  async createField(payload: FieldCreate): Promise<FieldResponse> {
    const database = loadDatabase();
    const field: FieldResponse = {
      id: crypto.randomUUID(),
      name: payload.name,
      external_code: payload.external_code,
      jurisdiction_code: payload.jurisdiction_code ?? 'BR',
      timezone: payload.timezone ?? 'America/Sao_Paulo',
      registration_status: 'ACTIVE',
      description_i18n: payload.description_i18n,
      metadata: payload.metadata ?? {},
      declared_area_ha: payload.declared_area_ha,
      calculated_area_ha: payload.declared_area_ha,
      boundary_id: payload.boundary ? crypto.randomUUID() : null,
      boundary_geojson: payload.boundary?.geometry ?? null,
      current_crop_cycle_id: null,
      current_crop_id: null,
      current_cultivar_id: null,
      current_technology_stack_id: null,
      current_season_code: null,
      current_cycle_status: null,
    };
    database.fields.unshift(field);
    saveDatabase(database);
    return wait(field);
  },

  async updateField(id: UUID, payload: Partial<FieldCreate> & { registration_status?: string }): Promise<FieldResponse> {
    const database = loadDatabase();
    const index = database.fields.findIndex((item) => item.id === id);
    if (index < 0) throw new Error('Talhão não encontrado.');
    database.fields[index] = { ...database.fields[index]!, ...payload } as FieldResponse;
    saveDatabase(database);
    return wait(database.fields[index]!);
  },

  async setFieldBoundary(id: UUID, geometry: FieldCreate['boundary']): Promise<FieldResponse> {
    const database = loadDatabase();
    const field = database.fields.find((item) => item.id === id);
    if (!field) throw new Error('Talhão não encontrado.');
    field.boundary_id = field.boundary_id ?? crypto.randomUUID();
    field.boundary_geojson = geometry?.geometry ?? null;
    saveDatabase(database);
    return wait(field);
  },

  async listCropCycles(fieldId?: UUID): Promise<CropCycleResponse[]> {
    const cycles = loadDatabase().cycles.filter((item) => !fieldId || item.field_id === fieldId);
    return wait(cycles);
  },

  async getCropCycle(id: UUID): Promise<CropCycleResponse> {
    const cycle = loadDatabase().cycles.find((item) => item.id === id);
    if (!cycle) throw new Error('Ciclo agrícola não encontrado.');
    return wait(cycle);
  },

  async createCropCycle(payload: CropCycleCreate): Promise<CropCycleResponse> {
    const database = loadDatabase();
    const cycle: CropCycleResponse = {
      id: crypto.randomUUID(),
      field_id: payload.field_id,
      crop_id: payload.crop_id,
      cultivar_id: payload.cultivar_id,
      technology_stack_id: payload.technology_stack_id,
      season_code: payload.season_code,
      status: payload.status ?? 'DRAFT',
      planting_date: payload.planting_date,
      emergence_at: payload.emergence_at,
      harvest_date: payload.harvest_date,
      timezone: payload.timezone ?? 'America/Sao_Paulo',
      cultivar_verification: payload.cultivar_id ? 'VERIFIED' : 'MISSING',
      stack_verification: payload.technology_stack_id ? 'VERIFIED' : 'NOT_APPLICABLE',
      dae: payload.emergence_at
        ? Math.max(0, Math.floor((Date.now() - new Date(payload.emergence_at).getTime()) / 86400000))
        : null,
    };
    database.cycles.unshift(cycle);
    const field = database.fields.find((item) => item.id === payload.field_id);
    if (field) {
      field.current_crop_cycle_id = cycle.id;
      field.current_crop_id = cycle.crop_id;
      field.current_cultivar_id = cycle.cultivar_id;
      field.current_technology_stack_id = cycle.technology_stack_id;
      field.current_season_code = cycle.season_code;
      field.current_cycle_status = cycle.status;
    }
    saveDatabase(database);
    return wait(cycle);
  },

  async updateCropCycle(id: UUID, payload: Partial<CropCycleCreate>): Promise<CropCycleResponse> {
    const database = loadDatabase();
    const cycle = database.cycles.find((item) => item.id === id);
    if (!cycle) throw new Error('Ciclo agrícola não encontrado.');
    Object.assign(cycle, payload);
    saveDatabase(database);
    return wait(cycle);
  },

  async listScoutingSessions(cropCycleId: UUID): Promise<ScoutingSessionResponse[]> {
    return wait(loadDatabase().sessions.filter((item) => item.crop_cycle_id === cropCycleId));
  },

  async createScoutingSession(cropCycleId: UUID, payload: ScoutingSessionCreate): Promise<ScoutingSessionResponse> {
    const database = loadDatabase();
    const session: ScoutingSessionResponse = {
      id: crypto.randomUUID(),
      crop_cycle_id: cropCycleId,
      status: payload.status ?? 'IN_PROGRESS',
      started_at: payload.started_at,
      completed_at: payload.completed_at,
      observation_count: 0,
      detected_count: 0,
    };
    database.sessions.unshift(session);
    saveDatabase(database);
    return wait(session);
  },

  async listObservations(sessionId: UUID): Promise<ScoutingObservationResponse[]> {
    return wait(loadDatabase().observations.filter((item) => item.scouting_session_id === sessionId));
  },

  async createObservation(sessionId: UUID, payload: ScoutingObservationCreate): Promise<ScoutingObservationResponse> {
    const database = loadDatabase();
    const observation: ScoutingObservationResponse = {
      id: crypto.randomUUID(),
      scouting_session_id: sessionId,
      biological_target_id: payload.biological_target_id,
      sampling_method_id: payload.sampling_method_id,
      observation_state: payload.observation_state ?? 'DETECTED',
      observed_at: payload.observed_at,
      point_geojson:
        payload.longitude != null && payload.latitude != null
          ? { type: 'Point', coordinates: [payload.longitude, payload.latitude] }
          : null,
      evidence_metadata: payload.evidence_metadata ?? {},
      notes_i18n: payload.notes_i18n,
      measurements: payload.measurements ?? [],
    };
    database.observations.unshift(observation);
    const session = database.sessions.find((item) => item.id === sessionId);
    if (session) {
      session.observation_count += 1;
      if (observation.observation_state === 'DETECTED') session.detected_count += 1;
    }
    saveDatabase(database);
    return wait(observation);
  },

  async listCrops(): Promise<CatalogCrop[]> {
    return wait(crops);
  },
  async listCompanies(): Promise<CatalogCompany[]> {
    return wait(companies);
  },
  async listCultivars(cropId?: UUID): Promise<CatalogCultivar[]> {
    return wait(cultivars.filter((item) => !cropId || item.crop_id === cropId));
  },
  async listTechnologyStacks(): Promise<TechnologyStack[]> {
    return wait(technologyStacks);
  },
  async listTargets(category?: string): Promise<BiologicalTarget[]> {
    return wait(targets.filter((item) => !category || item.category === category));
  },
  async listCropStages(cropId?: UUID): Promise<CropStage[]> {
    return wait(cropStages.filter((item) => !cropId || item.crop_id === cropId));
  },
  async listSamplingMethods(): Promise<SamplingMethod[]> {
    return wait(samplingMethods);
  },
  async listMonitoringMetrics(): Promise<MonitoringMetric[]> {
    return wait(monitoringMetrics);
  },
  async listActiveIngredients(): Promise<ActiveIngredient[]> {
    return wait(activeIngredients);
  },
  async getStageGuide(): Promise<StageGuideStage[]> {
    return wait(stageGuide);
  },
  async getTargetDetail(id: UUID): Promise<TargetDetail> {
    const target = findTarget(id);
    return wait({
      ...target,
      taxonomy_metadata: { demonstration_only: true },
      media: [],
      articles: articles.filter((article) => article.slug.includes(target.canonical_code.toLowerCase())),
      control_options: [
        { method_type: 'CULTURAL', title_i18n: { 'pt-BR': 'Prevenção e manejo cultural' }, guidance_i18n: { 'pt-BR': 'Reduza fontes de infestação e preserve a competitividade da cultura.' } },
        { method_type: 'MECHANICAL', title_i18n: { 'pt-BR': 'Controle mecânico ou físico' }, guidance_i18n: { 'pt-BR': 'Avalie viabilidade conforme estádio, distribuição e risco de dispersão.' } },
        { method_type: 'BIOLOGICAL', title_i18n: { 'pt-BR': 'Controle biológico' }, guidance_i18n: { 'pt-BR': 'Use agentes e condições de aplicação validados para o alvo.' } },
        { method_type: 'CHEMICAL', title_i18n: { 'pt-BR': 'Princípios ativos elegíveis' }, guidance_i18n: { 'pt-BR': 'A elegibilidade depende de registro, cultivar, trait, estágio, clima e histórico.' }, active_ingredients: activeIngredients },
      ],
    });
  },
  async getArticle(slug: string): Promise<KnowledgeArticle> {
    const article = articles.find((item) => item.slug === slug);
    if (!article) throw new Error('Artigo não encontrado.');
    return wait(article);
  },

  async listStewardshipPrograms(stackId: UUID): Promise<StewardshipProgram[]> {
    return wait(stackId === STACK_ID ? stewardshipPrograms : []);
  },
  async listStewardshipPlans(cycleId: UUID): Promise<StewardshipPlan[]> {
    return wait(loadDatabase().stewardshipPlans.filter((item) => item.crop_cycle_id === cycleId));
  },
  async createStewardshipPlan(cycleId: UUID, stackId: UUID): Promise<StewardshipPlan> {
    const database = loadDatabase();
    const plan: StewardshipPlan = {
      stewardship_plan_id: crypto.randomUUID(),
      crop_cycle_id: cycleId,
      technology_stack_id: stackId,
      status: 'DRAFT',
      refuge_percentage: null,
      minimum_distance_m: null,
      spatial_status: 'PENDING',
    };
    database.stewardshipPlans.unshift(plan);
    saveDatabase(database);
    return wait(plan);
  },
  async addRefugeArea(planId: UUID): Promise<StewardshipPlan> {
    const database = loadDatabase();
    const plan = database.stewardshipPlans.find((item) => item.stewardship_plan_id === planId);
    if (!plan) throw new Error('Plano não encontrado.');
    plan.refuge_percentage = 20;
    plan.minimum_distance_m = 420;
    plan.spatial_status = 'CALCULATED';
    plan.status = 'COMPLIANT';
    saveDatabase(database);
    return wait(plan);
  },
  async refreshStewardshipMetrics(planId: UUID): Promise<StewardshipPlan> {
    const plan = loadDatabase().stewardshipPlans.find((item) => item.stewardship_plan_id === planId);
    if (!plan) throw new Error('Plano não encontrado.');
    return wait(plan);
  },

  async submitAssessment(cycleId: UUID, payload: AssessmentCreate): Promise<AssessmentAccepted> {
    const database = loadDatabase();
    const assessmentId = crypto.randomUUID();
    const assessment: AssessmentDetail = {
      assessment_id: assessmentId,
      crop_cycle_id: cycleId,
      biological_target_id: payload.biological_target_id,
      status: 'QUEUED',
      final_decision: null,
      decision_summary_i18n: null,
      job_id: crypto.randomUUID(),
      job_status: 'QUEUED',
      created_at: new Date().toISOString(),
      completed_at: null,
      request_payload: payload as unknown as Record<string, unknown>,
      normalized_input: null,
      result_document: null,
      candidates: [],
    };
    database.assessments.unshift(assessment);
    saveDatabase(database);
    window.setTimeout(() => completeMockAssessment(assessmentId), 1200);
    return wait({
      assessment_id: assessmentId,
      job_id: assessment.job_id!,
      status: 'QUEUED',
      status_url: `/v2/application-assessments/${assessmentId}/status`,
      replayed: false,
    });
  },
  async getAssessmentStatus(id: UUID): Promise<AssessmentStatus> {
    const assessment = loadDatabase().assessments.find((item) => item.assessment_id === id);
    if (!assessment) throw new Error('Avaliação não encontrada.');
    return wait(assessment);
  },
  async getAssessment(id: UUID): Promise<AssessmentDetail> {
    const assessment = loadDatabase().assessments.find((item) => item.assessment_id === id);
    if (!assessment) throw new Error('Avaliação não encontrada.');
    return wait(assessment);
  },

  reset(): void {
    localStorage.removeItem(STORAGE_KEY);
  },
};

function completeMockAssessment(id: UUID): void {
  const database = loadDatabase();
  const assessment = database.assessments.find((item) => item.assessment_id === id);
  if (!assessment) return;
  const target = targets.find((item) => item.id === assessment.biological_target_id) ?? targets[0]!;
  assessment.status = 'COMPLETED';
  assessment.job_status = 'COMPLETED';
  assessment.final_decision = 'ELIGIBLE_WITH_CONDITIONS';
  assessment.completed_at = new Date().toISOString();
  assessment.decision_summary_i18n = {
    'pt-BR': 'Há alternativas elegíveis, condicionadas à confirmação de clima, estágio e regras publicadas.',
  };
  assessment.normalized_input = { crop_cycle_id: assessment.crop_cycle_id, target: target.canonical_code };
  assessment.result_document = { schema_version: '2.0', demonstration_only: true };
  assessment.candidates = [
    {
      candidate_id: crypto.randomUUID(),
      sequence_no: 1,
      candidate_type: 'CONTROL_ACTION',
      control_action_id: crypto.randomUUID(),
      decision: 'ELIGIBLE',
      summary_i18n: { 'pt-BR': 'Alternativa cultural e preventiva elegível.' },
      checks: [
        {
          check_code: 'INTEGRATED_ALTERNATIVES',
          status: 'PASSED',
          severity: 'INFO',
          rule_effect: 'ALLOW',
          is_blocking: false,
          message_i18n: { 'pt-BR': 'Há alternativa não química para comparação.' },
          details: {},
        },
      ],
    },
    {
      candidate_id: crypto.randomUUID(),
      sequence_no: 2,
      candidate_type: 'ACTIVE_INGREDIENT',
      active_ingredient_id: activeIngredients[0]!.id,
      application_mode: String((assessment.request_payload as unknown as AssessmentCreate).application_mode ?? 'OVER_THE_TOP'),
      decision: 'ELIGIBLE_WITH_CONDITIONS',
      summary_i18n: { 'pt-BR': 'Candidato demonstrativo sujeito a validação regulatória.' },
      checks: [
        {
          check_code: 'TRAIT_COMPATIBILITY',
          status: 'WARNING',
          severity: 'CONDITIONAL',
          rule_effect: 'ALLOW_WITH_CONDITIONS',
          is_blocking: false,
          message_i18n: { 'pt-BR': 'Compatibilidade genética demonstrativa condicionada.' },
          details: { demonstration_only: true },
        },
        {
          check_code: 'WEATHER_WINDOW',
          status: 'WARNING',
          severity: 'CONDITIONAL',
          rule_effect: 'ALLOW_WITH_CONDITIONS',
          is_blocking: false,
          message_i18n: { 'pt-BR': 'Confirme os dados climáticos no momento da operação.' },
          details: {},
        },
      ],
    },
  ];
  saveDatabase(database);
}

export const demoConstants = {
  cottonId: COTTON_ID,
  fieldId: FIELD_ID,
  cropCycleId: CYCLE_ID,
  technologyStackId: STACK_ID,
  targetIds,
};
