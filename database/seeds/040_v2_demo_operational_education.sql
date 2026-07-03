-- AgriSentry - Cotton
-- V2 Part 5A / Seed 040
-- Demonstration-only operational, genetic and educational data.
--
-- IMPORTANT:
-- - This seed is not a regulatory catalog.
-- - It does not contain field-use recommendations, doses or thresholds.
-- - Cultivars and biotechnology traits are fictitious and visibly marked DEMO.
-- - Biological targets are included only to exercise search and education screens.

BEGIN;

-- ---------------------------------------------------------------------------
-- Demo tenant
-- ---------------------------------------------------------------------------

INSERT INTO mipd.users (
    id, email, full_name, preferred_locale, external_auth_subject
)
VALUES (
    'a1111111-1111-4111-8111-111111111111',
    'guest@agrisentry.demo',
    'Usuário de Demonstração AgriSentry',
    'pt-BR',
    'agrisentry-demo-user'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO mipd.organizations (
    id, slug, name, default_locale, default_timezone, jurisdiction_code
)
VALUES (
    'b2222222-2222-4222-8222-222222222222',
    'agrisentry-demo',
    'Fazenda Demonstrativa AgriSentry',
    'pt-BR',
    'America/Sao_Paulo',
    'BR'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO mipd.organization_members (
    organization_id, user_id, role
)
VALUES (
    'b2222222-2222-4222-8222-222222222222',
    'a1111111-1111-4111-8111-111111111111',
    'OWNER'
)
ON CONFLICT (organization_id, user_id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Source and published demo catalog release
-- ---------------------------------------------------------------------------

INSERT INTO integration.data_sources (
    id,
    code,
    names_i18n,
    descriptions_i18n,
    source_type,
    authority_level,
    jurisdiction_code
)
VALUES (
    '52000000-0000-4000-8000-000000000001',
    'AGRISENTRY_DEMO_CONTENT',
    '{"pt-BR":"Conteúdo demonstrativo AgriSentry","en":"AgriSentry demonstration content"}',
    '{"pt-BR":"Dados fictícios e descritivos para testes de interface.","en":"Fictitious descriptive data for interface testing."}',
    'INTERNAL',
    'INTERNAL_POLICY',
    'BR'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO integration.source_documents (
    id,
    data_source_id,
    external_identifier,
    titles_i18n,
    media_type,
    content_hash_sha256,
    metadata
)
VALUES (
    '53000000-0000-4000-8000-000000000001',
    '52000000-0000-4000-8000-000000000001',
    'agrisentry-v2-demo-content-2026-07',
    '{"pt-BR":"Catálogo demonstrativo V2","en":"V2 demonstration catalog"}',
    'application/json',
    repeat('a', 64),
    '{"demonstration_only":true,"regulatory_authority":false}'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.catalog_releases (
    id,
    release_key,
    version,
    status,
    data_as_of,
    content_hash_sha256,
    notes_i18n,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES (
    '51000000-0000-4000-8000-000000000001',
    'agrisentry-demo-v2',
    '2026.07-demo',
    'PUBLISHED',
    CURRENT_TIMESTAMP,
    repeat('b', 64),
    '{"pt-BR":"Release demonstrativo, sem validade regulatória.","en":"Demonstration release without regulatory validity."}',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.published_catalogs (
    release_key, release_id, switched_by
)
VALUES (
    'agrisentry-demo-v2',
    '51000000-0000-4000-8000-000000000001',
    'a1111111-1111-4111-8111-111111111111'
)
ON CONFLICT (release_key) DO UPDATE
SET
    release_id = EXCLUDED.release_id,
    switched_at = CURRENT_TIMESTAMP,
    switched_by = EXCLUDED.switched_by;

-- ---------------------------------------------------------------------------
-- Cotton crop, demo company, cultivars, traits and technology stack
-- ---------------------------------------------------------------------------

INSERT INTO catalog.crops (
    id, code, scientific_name
)
VALUES (
    '54000000-0000-4000-8000-000000000001',
    'COTTON',
    'Gossypium hirsutum'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.crop_revisions (
    id,
    crop_id,
    revision_number,
    catalog_release_id,
    status,
    names_i18n,
    descriptions_i18n,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES (
    '54100000-0000-4000-8000-000000000001',
    '54000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Algodão","en":"Cotton"}',
    '{"pt-BR":"Cultura principal da demonstração AgriSentry - Cotton.","en":"Main crop of the AgriSentry - Cotton demonstration."}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('c', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.companies (
    id, canonical_name, country_code
)
VALUES (
    '55000000-0000-4000-8000-000000000001',
    'AgriSentry Seeds Demo',
    'BR'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.company_revisions (
    id,
    company_id,
    revision_number,
    catalog_release_id,
    status,
    trade_names_i18n,
    descriptions_i18n,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES (
    '55100000-0000-4000-8000-000000000001',
    '55000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Empresa fictícia de sementes","en":"Fictitious seed company"}',
    '{"pt-BR":"Entidade usada apenas para testar filtros de empresa.","en":"Entity used only to test company filters."}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('d', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.cultivars (
    id, crop_id, canonical_denomination, internal_code
)
VALUES
(
    '56000000-0000-4000-8000-000000000001',
    '54000000-0000-4000-8000-000000000001',
    'ASC DEMO CONV 100',
    'ASC-DEMO-CONV-100'
),
(
    '56000000-0000-4000-8000-000000000002',
    '54000000-0000-4000-8000-000000000001',
    'ASC DEMO TECH 200',
    'ASC-DEMO-TECH-200'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.cultivar_revisions (
    id,
    cultivar_id,
    revision_number,
    catalog_release_id,
    status,
    descriptions_i18n,
    maturity_group,
    cycle_days_min,
    cycle_days_max,
    plant_architecture_i18n,
    growth_habit_i18n,
    agronomic_profile,
    fiber_profile,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES
(
    '56100000-0000-4000-8000-000000000001',
    '56000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Cultivar convencional fictícia para teste.","en":"Fictitious conventional cultivar for testing."}',
    'DEMO',
    100,
    140,
    '{"pt-BR":"Arquitetura demonstrativa","en":"Demonstration architecture"}',
    '{"pt-BR":"Hábito demonstrativo","en":"Demonstration growth habit"}',
    '{"demonstration_only":true,"vigor_class":"MEDIUM"}',
    '{}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('e', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
),
(
    '56100000-0000-4000-8000-000000000002',
    '56000000-0000-4000-8000-000000000002',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Cultivar biotecnológica fictícia para teste de regras.","en":"Fictitious biotech cultivar for rule testing."}',
    'DEMO',
    100,
    140,
    '{"pt-BR":"Arquitetura demonstrativa","en":"Demonstration architecture"}',
    '{"pt-BR":"Hábito demonstrativo","en":"Demonstration growth habit"}',
    '{"demonstration_only":true,"vigor_class":"HIGH"}',
    '{}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('f', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.cultivar_company_roles (
    cultivar_id,
    company_id,
    role,
    jurisdiction_code,
    valid_from,
    source_document_id
)
VALUES
(
    '56000000-0000-4000-8000-000000000001',
    '55000000-0000-4000-8000-000000000001',
    'OWNER',
    'BR',
    CURRENT_DATE,
    '53000000-0000-4000-8000-000000000001'
),
(
    '56000000-0000-4000-8000-000000000002',
    '55000000-0000-4000-8000-000000000001',
    'OWNER',
    'BR',
    CURRENT_DATE,
    '53000000-0000-4000-8000-000000000001'
)
ON CONFLICT DO NOTHING;

INSERT INTO catalog.biotech_traits (
    id, code, category
)
VALUES
(
    '57000000-0000-4000-8000-000000000001',
    'DEMO_HT_A',
    'HERBICIDE_TOLERANCE'
),
(
    '57000000-0000-4000-8000-000000000002',
    'DEMO_IP_B',
    'INSECT_PROTECTION'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.biotech_trait_revisions (
    id,
    trait_id,
    revision_number,
    catalog_release_id,
    status,
    names_i18n,
    descriptions_i18n,
    phenotype_i18n,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES
(
    '57100000-0000-4000-8000-000000000001',
    '57000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Tolerância demonstrativa A","en":"Demonstration tolerance A"}',
    '{"pt-BR":"Trait fictício. Não representa tecnologia comercial.","en":"Fictitious trait. It does not represent commercial technology."}',
    '{"pt-BR":"Fenótipo demonstrativo","en":"Demonstration phenotype"}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('1', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
),
(
    '57100000-0000-4000-8000-000000000002',
    '57000000-0000-4000-8000-000000000002',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Proteção demonstrativa B","en":"Demonstration protection B"}',
    '{"pt-BR":"Trait fictício. Não representa tecnologia comercial.","en":"Fictitious trait. It does not represent commercial technology."}',
    '{"pt-BR":"Fenótipo demonstrativo","en":"Demonstration phenotype"}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('2', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.technology_stacks (
    id, code, owner_company_id
)
VALUES (
    '58000000-0000-4000-8000-000000000001',
    'ASC_DEMO_STACK_HT_IP',
    '55000000-0000-4000-8000-000000000001'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.technology_stack_revisions (
    id,
    technology_stack_id,
    revision_number,
    catalog_release_id,
    status,
    names_i18n,
    descriptions_i18n,
    stewardship_summary_i18n,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES (
    '58100000-0000-4000-8000-000000000001',
    '58000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Stack demonstrativo HT + IP","en":"Demonstration HT + IP stack"}',
    '{"pt-BR":"Pacote fictício usado para testar seleção e auditoria.","en":"Fictitious package used to test selection and auditing."}',
    '{"pt-BR":"Nenhuma regra real de refúgio está incluída.","en":"No real refuge rule is included."}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('3', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO catalog.technology_stack_traits (
    technology_stack_id, trait_id, is_primary
)
VALUES
(
    '58000000-0000-4000-8000-000000000001',
    '57000000-0000-4000-8000-000000000001',
    TRUE
),
(
    '58000000-0000-4000-8000-000000000001',
    '57000000-0000-4000-8000-000000000002',
    TRUE
)
ON CONFLICT DO NOTHING;

INSERT INTO catalog.cultivar_technology_stacks (
    id,
    cultivar_id,
    technology_stack_id,
    jurisdiction_code,
    valid_from,
    verification_status,
    source_document_id,
    verified_by,
    verified_at
)
VALUES (
    '58200000-0000-4000-8000-000000000001',
    '56000000-0000-4000-8000-000000000002',
    '58000000-0000-4000-8000-000000000001',
    'BR',
    CURRENT_DATE,
    'PUBLISHED',
    '53000000-0000-4000-8000-000000000001',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Demonstration phenology
-- ---------------------------------------------------------------------------

INSERT INTO agronomy.crop_stages (
    id, crop_id, code, display_order
)
VALUES
('59000000-0000-4000-8000-000000000001', '54000000-0000-4000-8000-000000000001', 'V', 1),
('59000000-0000-4000-8000-000000000002', '54000000-0000-4000-8000-000000000001', 'B', 2),
('59000000-0000-4000-8000-000000000003', '54000000-0000-4000-8000-000000000001', 'F', 3),
('59000000-0000-4000-8000-000000000004', '54000000-0000-4000-8000-000000000001', 'C', 4)
ON CONFLICT (id) DO NOTHING;

INSERT INTO agronomy.crop_stage_revisions (
    id,
    crop_stage_id,
    revision_number,
    catalog_release_id,
    status,
    names_i18n,
    descriptions_i18n,
    dae_start,
    dae_end,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES
(
    '59100000-0000-4000-8000-000000000001',
    '59000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Vegetativo (demo)","en":"Vegetative (demo)"}',
    '{"pt-BR":"Intervalo fictício para navegação visual.","en":"Fictitious interval for visual navigation."}',
    0,
    25,
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('4', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
),
(
    '59100000-0000-4000-8000-000000000002',
    '59000000-0000-4000-8000-000000000002',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Botão floral (demo)","en":"Squaring (demo)"}',
    '{"pt-BR":"Intervalo fictício para navegação visual.","en":"Fictitious interval for visual navigation."}',
    26,
    45,
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('5', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
),
(
    '59100000-0000-4000-8000-000000000003',
    '59000000-0000-4000-8000-000000000003',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Florescimento (demo)","en":"Flowering (demo)"}',
    '{"pt-BR":"Intervalo fictício para navegação visual.","en":"Fictitious interval for visual navigation."}',
    46,
    80,
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('6', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
),
(
    '59100000-0000-4000-8000-000000000004',
    '59000000-0000-4000-8000-000000000004',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Maturação e abertura (demo)","en":"Maturation and opening (demo)"}',
    '{"pt-BR":"Intervalo fictício para navegação visual.","en":"Fictitious interval for visual navigation."}',
    81,
    160,
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('7', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Biological targets used to exercise universal scouting and education
-- ---------------------------------------------------------------------------

INSERT INTO agronomy.biological_targets (
    id, category, scientific_name, canonical_code
)
VALUES
('5a000000-0000-4000-8000-000000000001', 'WEED', 'Amaranthus palmeri', 'WEED_AMARANTHUS_PALMERI'),
('5a000000-0000-4000-8000-000000000002', 'WEED', 'Bidens pilosa', 'WEED_BIDENS_PILOSA'),
('5a000000-0000-4000-8000-000000000003', 'WEED', 'Eleusine indica', 'WEED_ELEUSINE_INDICA'),
('5a000000-0000-4000-8000-000000000004', 'WEED', 'Digitaria insularis', 'WEED_DIGITARIA_INSULARIS'),
('5a000000-0000-4000-8000-000000000005', 'WEED', 'Conyza spp.', 'WEED_CONYZA_SPP'),
('5a000000-0000-4000-8000-000000000006', 'WEED', 'Ipomoea spp.', 'WEED_IPOMOEA_SPP'),
('5a000000-0000-4000-8000-000000000007', 'INSECT', 'Anthonomus grandis', 'INSECT_ANTHONOMUS_GRANDIS'),
('5a000000-0000-4000-8000-000000000008', 'INSECT', 'Spodoptera frugiperda', 'INSECT_SPODOPTERA_FRUGIPERDA'),
('5a000000-0000-4000-8000-000000000009', 'DISEASE', NULL, 'DISEASE_COTTON_LEAF_SPOT_DEMO'),
('5a000000-0000-4000-8000-000000000010', 'NEMATODE', 'Meloidogyne incognita', 'NEMATODE_MELOIDOGYNE_INCOGNITA')
ON CONFLICT (id) DO NOTHING;

INSERT INTO agronomy.biological_target_revisions (
    id,
    biological_target_id,
    revision_number,
    catalog_release_id,
    status,
    common_names_i18n,
    descriptions_i18n,
    identification_i18n,
    symptoms_i18n,
    damage_i18n,
    lifecycle_i18n,
    taxonomy_metadata,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES
('5a100000-0000-4000-8000-000000000001','5a000000-0000-4000-8000-000000000001',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Caruru-palmeri","en":"Palmer amaranth"}','{"pt-BR":"Registro educacional demonstrativo.","en":"Demonstration educational record."}','{"pt-BR":"Compare folhas, pecíolos e hábito de crescimento; confirme em fonte técnica.","en":"Compare leaves, petioles and growth habit; confirm with a technical source."}',NULL,'{"pt-BR":"Pode competir com a cultura quando presente em alta densidade.","en":"It may compete with the crop when present at high density."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('8',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000002','5a000000-0000-4000-8000-000000000002',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Picão-preto","en":"Beggar-ticks"}','{"pt-BR":"Registro educacional demonstrativo.","en":"Demonstration educational record."}','{"pt-BR":"Observe folhas opostas e estruturas reprodutivas; confirme a identificação.","en":"Observe opposite leaves and reproductive structures; confirm identification."}',NULL,'{"pt-BR":"A presença pode dificultar o manejo e a colheita.","en":"Presence may complicate management and harvest."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('9',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000003','5a000000-0000-4000-8000-000000000003',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Capim-pé-de-galinha","en":"Goosegrass"}','{"pt-BR":"Registro educacional demonstrativo.","en":"Demonstration educational record."}','{"pt-BR":"Observe a base achatada e a disposição das espiguetas; confirme em campo.","en":"Observe the flattened base and spike arrangement; confirm in the field."}',NULL,'{"pt-BR":"Gramínea competitiva em fases iniciais.","en":"Competitive grass during early stages."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('a',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000004','5a000000-0000-4000-8000-000000000004',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Capim-amargoso","en":"Sourgrass"}','{"pt-BR":"Registro educacional demonstrativo.","en":"Demonstration educational record."}','{"pt-BR":"Observe perfilhamento e estruturas vegetativas; confirme a espécie.","en":"Observe tillering and vegetative structures; confirm the species."}',NULL,'{"pt-BR":"Plantas estabelecidas podem exigir planejamento integrado.","en":"Established plants may require integrated planning."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('b',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000005','5a000000-0000-4000-8000-000000000005',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Buva","en":"Horseweed"}','{"pt-BR":"Grupo demonstrativo para navegação.","en":"Demonstration group for navigation."}','{"pt-BR":"A identificação em espécie deve ser confirmada por especialista.","en":"Species-level identification should be confirmed by a specialist."}',NULL,'{"pt-BR":"Pode interferir antes da implantação da cultura.","en":"It may interfere before crop establishment."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('c',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000006','5a000000-0000-4000-8000-000000000006',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Corda-de-viola","en":"Morning-glory"}','{"pt-BR":"Grupo demonstrativo para navegação.","en":"Demonstration group for navigation."}','{"pt-BR":"Observe o hábito trepador e confirme a espécie antes da decisão.","en":"Observe the climbing habit and confirm the species before a decision."}',NULL,'{"pt-BR":"Pode dificultar operações e colheita.","en":"It may complicate field operations and harvest."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('d',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000007','5a000000-0000-4000-8000-000000000007',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Bicudo-do-algodoeiro","en":"Cotton boll weevil"}','{"pt-BR":"Registro educacional demonstrativo.","en":"Demonstration educational record."}','{"pt-BR":"Compare o adulto e os danos em estruturas reprodutivas; confirme por monitoramento.","en":"Compare adults and reproductive-structure damage; confirm through monitoring."}','{"pt-BR":"Estruturas reprodutivas podem apresentar sinais de ataque.","en":"Reproductive structures may show attack signs."}','{"pt-BR":"O risco depende da pressão e do estágio da cultura.","en":"Risk depends on pressure and crop stage."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('e',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000008','5a000000-0000-4000-8000-000000000008',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Lagarta-do-cartucho","en":"Fall armyworm"}','{"pt-BR":"Registro educacional demonstrativo.","en":"Demonstration educational record."}','{"pt-BR":"Confirme características da lagarta e o tipo de dano.","en":"Confirm larval characteristics and damage type."}','{"pt-BR":"Folhas e estruturas podem apresentar consumo.","en":"Leaves and structures may show feeding."}','{"pt-BR":"A decisão depende do monitoramento e da genética da cultivar.","en":"The decision depends on monitoring and cultivar genetics."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('f',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000009','5a000000-0000-4000-8000-000000000009',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Mancha foliar do algodoeiro (demo)","en":"Cotton leaf spot (demo)"}','{"pt-BR":"Alvo genérico para testar o módulo de doenças.","en":"Generic target for testing the disease module."}','{"pt-BR":"Compare sinais e sintomas com material técnico validado.","en":"Compare signs and symptoms with validated technical material."}','{"pt-BR":"Lesões foliares demonstrativas.","en":"Demonstration leaf lesions."}','{"pt-BR":"A severidade precisa ser medida antes da decisão.","en":"Severity must be measured before a decision."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('0',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('5a100000-0000-4000-8000-000000000010','5a000000-0000-4000-8000-000000000010',1,'51000000-0000-4000-8000-000000000001','PUBLISHED','{"pt-BR":"Nematoide-das-galhas","en":"Root-knot nematode"}','{"pt-BR":"Registro educacional demonstrativo.","en":"Demonstration educational record."}','{"pt-BR":"A confirmação exige amostragem e diagnóstico adequado.","en":"Confirmation requires appropriate sampling and diagnosis."}','{"pt-BR":"Raízes e reboleiras podem apresentar alterações.","en":"Roots and field patches may show changes."}','{"pt-BR":"O impacto depende da população e das condições do talhão.","en":"Impact depends on population and field conditions."}',NULL,'{"demo":true}','53000000-0000-4000-8000-000000000001',CURRENT_TIMESTAMP,repeat('1',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP)
ON CONFLICT (id) DO NOTHING;

INSERT INTO agronomy.target_crop_relations (
    id,
    biological_target_id,
    crop_id,
    jurisdiction_code,
    is_host,
    importance_rank,
    source_document_id,
    valid_from
)
SELECT
    ('5a2' || lpad(row_number() OVER (ORDER BY target.id)::TEXT, 5, '0') || '-0000-4000-8000-000000000001')::UUID,
    target.id,
    '54000000-0000-4000-8000-000000000001',
    'BR',
    TRUE,
    50,
    '53000000-0000-4000-8000-000000000001',
    CURRENT_DATE
FROM agronomy.biological_targets AS target
WHERE target.id IN (
    '5a000000-0000-4000-8000-000000000001',
    '5a000000-0000-4000-8000-000000000002',
    '5a000000-0000-4000-8000-000000000003',
    '5a000000-0000-4000-8000-000000000004',
    '5a000000-0000-4000-8000-000000000005',
    '5a000000-0000-4000-8000-000000000006',
    '5a000000-0000-4000-8000-000000000007',
    '5a000000-0000-4000-8000-000000000008',
    '5a000000-0000-4000-8000-000000000009',
    '5a000000-0000-4000-8000-000000000010'
)
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- Monitoring methods and metrics
-- ---------------------------------------------------------------------------

INSERT INTO agronomy.sampling_methods (
    id, code
)
VALUES (
    '5b000000-0000-4000-8000-000000000001',
    'DEMO_ZIGZAG_FIELD_WALK'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO agronomy.sampling_method_revisions (
    id,
    sampling_method_id,
    revision_number,
    catalog_release_id,
    status,
    names_i18n,
    instructions_i18n,
    default_sample_size,
    equipment_i18n,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES (
    '5b100000-0000-4000-8000-000000000001',
    '5b000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Caminhamento em zigue-zague (demo)","en":"Zigzag field walk (demo)"}',
    '{"pt-BR":"Método fictício para exercitar o formulário. Defina o plano amostral com responsável técnico.","en":"Fictitious method for exercising the form. Define the sampling plan with a technical professional."}',
    10,
    '{"pt-BR":"Prancheta ou dispositivo móvel","en":"Clipboard or mobile device"}',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('2', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO agronomy.monitoring_metrics (
    id,
    code,
    value_type,
    unit_code,
    decimal_places,
    minimum_value,
    names_i18n,
    descriptions_i18n
)
VALUES
('5c000000-0000-4000-8000-000000000001','PLANTS_PER_SQUARE_METER','DECIMAL','plants/m2',2,0,'{"pt-BR":"Plantas por metro quadrado","en":"Plants per square meter"}','{"pt-BR":"Métrica genérica para densidade de plantas daninhas.","en":"Generic weed-density metric."}'),
('5c000000-0000-4000-8000-000000000002','PERCENT_DAMAGED_STRUCTURES','PERCENTAGE','%',2,0,'{"pt-BR":"Estruturas danificadas","en":"Damaged structures"}','{"pt-BR":"Percentual observado em uma amostra definida.","en":"Percentage observed in a defined sample."}'),
('5c000000-0000-4000-8000-000000000003','COUNT_PER_TRAP','COUNT_PER_UNIT','count/trap',2,0,'{"pt-BR":"Contagem por armadilha","en":"Count per trap"}','{"pt-BR":"Contagem vinculada ao período e tipo de armadilha.","en":"Count linked to the period and trap type."}'),
('5c000000-0000-4000-8000-000000000004','PRESENCE_ABSENCE','PRESENCE_ABSENCE',NULL,0,NULL,'{"pt-BR":"Presença ou ausência","en":"Presence or absence"}','{"pt-BR":"Registro binário de presença.","en":"Binary presence record."}')
ON CONFLICT (id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Educational hub articles and stage cards
-- ---------------------------------------------------------------------------

INSERT INTO education.knowledge_articles (
    id, slug, article_kind, crop_id, biological_target_id
)
VALUES
('60000000-0000-4000-8000-000000000001','manejo-integrado-algodao-demo','INTEGRATED_MANAGEMENT','54000000-0000-4000-8000-000000000001',NULL),
('60000000-0000-4000-8000-000000000002','identificacao-plantas-daninhas-demo','IDENTIFICATION','54000000-0000-4000-8000-000000000001',NULL),
('60000000-0000-4000-8000-000000000003','monitoramento-universal-demo','MONITORING_GUIDE','54000000-0000-4000-8000-000000000001',NULL)
ON CONFLICT (id) DO NOTHING;

INSERT INTO education.knowledge_article_revisions (
    id,
    article_id,
    revision_number,
    catalog_release_id,
    status,
    title_i18n,
    summary_i18n,
    body_markdown_i18n,
    key_points,
    source_document_id,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES
(
    '60100000-0000-4000-8000-000000000001',
    '60000000-0000-4000-8000-000000000001',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Manejo integrado no algodoeiro — demonstração","en":"Integrated cotton management — demonstration"}',
    '{"pt-BR":"Visão geral das gavetas cultural, mecânica, biológica, genética e química.","en":"Overview of cultural, mechanical, biological, genetic and chemical drawers."}',
    '{"pt-BR":"# Conteúdo demonstrativo\n\nO manejo integrado começa pela identificação, pelo monitoramento e pela prevenção. As alternativas devem ser combinadas de acordo com o alvo, o estágio da cultura, a genética, o clima, o histórico e as regras publicadas.\n\nEste texto não substitui recomendação técnica.","en":"# Demonstration content\n\nIntegrated management starts with identification, monitoring and prevention. Alternatives must be combined according to the target, crop stage, genetics, weather, history and published rules.\n\nThis text does not replace technical advice."}',
    '[{"pt-BR":"Identificar antes de intervir","en":"Identify before intervening"},{"pt-BR":"Cruzar pressão e estágio","en":"Cross pressure and stage"},{"pt-BR":"Registrar o histórico","en":"Record history"}]',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('3', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
),
(
    '60100000-0000-4000-8000-000000000002',
    '60000000-0000-4000-8000-000000000002',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Identificação de plantas daninhas — demonstração","en":"Weed identification — demonstration"}',
    '{"pt-BR":"Estrutura para comparar fotos, nomes e características.","en":"Structure for comparing photos, names and characteristics."}',
    '{"pt-BR":"# Identificação\n\nUse fotografias licenciadas, múltiplos estádios da planta e características diagnósticas. A aplicação deve permitir comparar espécies semelhantes e registrar incerteza.","en":"# Identification\n\nUse licensed photographs, multiple plant stages and diagnostic features. The application should allow comparison of similar species and recording uncertainty."}',
    '[{"pt-BR":"Não decidir por uma única foto","en":"Do not decide from a single photo"},{"pt-BR":"Registrar estádio e localização","en":"Record stage and location"}]',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('4', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
),
(
    '60100000-0000-4000-8000-000000000003',
    '60000000-0000-4000-8000-000000000003',
    1,
    '51000000-0000-4000-8000-000000000001',
    'PUBLISHED',
    '{"pt-BR":"Monitoramento universal — demonstração","en":"Universal scouting — demonstration"}',
    '{"pt-BR":"Registro de plantas daninhas, insetos, doenças e nematoides.","en":"Recording weeds, insects, diseases and nematodes."}',
    '{"pt-BR":"# Monitoramento\n\nCada observação pode armazenar alvo, método, posição, evidências e métricas tipadas. O nível de ação deve vir de regra publicada, nunca de valor inventado pelo software.","en":"# Scouting\n\nEach observation can store target, method, position, evidence and typed metrics. The action threshold must come from a published rule, never from a value invented by the software."}',
    '[{"pt-BR":"Amostragem rastreável","en":"Traceable sampling"},{"pt-BR":"Métricas tipadas","en":"Typed metrics"}]',
    '53000000-0000-4000-8000-000000000001',
    CURRENT_TIMESTAMP,
    repeat('5', 64),
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    'a1111111-1111-4111-8111-111111111111',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO education.article_crop_stages (
    article_id, crop_stage_id, display_order
)
SELECT
    '60000000-0000-4000-8000-000000000001',
    stage.id,
    stage.display_order
FROM agronomy.crop_stages AS stage
WHERE stage.crop_id = '54000000-0000-4000-8000-000000000001'
ON CONFLICT DO NOTHING;

INSERT INTO education.article_crop_stages (
    article_id, crop_stage_id, display_order
)
SELECT
    '60000000-0000-4000-8000-000000000002',
    stage.id,
    stage.display_order
FROM agronomy.crop_stages AS stage
WHERE stage.crop_id = '54000000-0000-4000-8000-000000000001'
ON CONFLICT DO NOTHING;

INSERT INTO education.stage_target_cards (
    id,
    crop_id,
    crop_stage_id,
    biological_target_id,
    target_window_type,
    prominence_rank,
    headline_i18n,
    guidance_i18n,
    knowledge_article_id,
    catalog_release_id,
    source_document_id,
    status,
    valid_from,
    content_hash_sha256,
    created_by,
    reviewed_by,
    published_by,
    reviewed_at,
    published_at
)
VALUES
('61000000-0000-4000-8000-000000000001','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000001','5a000000-0000-4000-8000-000000000001','EDUCATIONAL',95,'{"pt-BR":"Reconheça plantas daninhas cedo","en":"Recognize weeds early"}','{"pt-BR":"Use o cartão para identificação e registro; nenhuma intervenção é liberada por este seed.","en":"Use the card for identification and recording; no intervention is released by this seed."}','60000000-0000-4000-8000-000000000002','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('6',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('61000000-0000-4000-8000-000000000002','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000001','5a000000-0000-4000-8000-000000000002','EDUCATIONAL',90,'{"pt-BR":"Compare folhas e estruturas","en":"Compare leaves and structures"}','{"pt-BR":"Registre a identificação com nível de confiança.","en":"Record identification with a confidence level."}','60000000-0000-4000-8000-000000000002','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('7',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('61000000-0000-4000-8000-000000000003','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000001','5a000000-0000-4000-8000-000000000003','EDUCATIONAL',88,'{"pt-BR":"Gramíneas em estabelecimento","en":"Grasses during establishment"}','{"pt-BR":"Mapeie reboleiras e densidade observada.","en":"Map patches and observed density."}','60000000-0000-4000-8000-000000000002','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('8',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('61000000-0000-4000-8000-000000000004','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000001','5a000000-0000-4000-8000-000000000008','MONITORING',80,'{"pt-BR":"Monitore danos iniciais","en":"Monitor early damage"}','{"pt-BR":"Cruze observação, cultivar e stack antes de avaliar qualquer intervenção.","en":"Cross observation, cultivar and stack before evaluating any intervention."}','60000000-0000-4000-8000-000000000003','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('9',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('61000000-0000-4000-8000-000000000005','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000002','5a000000-0000-4000-8000-000000000007','MONITORING',98,'{"pt-BR":"Atenção às estruturas reprodutivas","en":"Watch reproductive structures"}','{"pt-BR":"O alerta depende de métrica e regra publicada.","en":"The alert depends on a metric and a published rule."}','60000000-0000-4000-8000-000000000003','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('a',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('61000000-0000-4000-8000-000000000006','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000003','5a000000-0000-4000-8000-000000000009','DAMAGE_RISK',85,'{"pt-BR":"Registre severidade e evolução","en":"Record severity and progression"}','{"pt-BR":"Compare sintomas e mantenha histórico temporal.","en":"Compare symptoms and maintain a temporal history."}','60000000-0000-4000-8000-000000000003','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('b',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('61000000-0000-4000-8000-000000000007','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000004','5a000000-0000-4000-8000-000000000006','EDUCATIONAL',75,'{"pt-BR":"Evite interferência na colheita","en":"Avoid harvest interference"}','{"pt-BR":"Registre plantas remanescentes e risco de produção de sementes.","en":"Record surviving plants and seed-production risk."}','60000000-0000-4000-8000-000000000002','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('c',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP),
('61000000-0000-4000-8000-000000000008','54000000-0000-4000-8000-000000000001','59000000-0000-4000-8000-000000000001','5a000000-0000-4000-8000-000000000010','MONITORING',70,'{"pt-BR":"Diagnóstico começa pela amostragem","en":"Diagnosis starts with sampling"}','{"pt-BR":"Use amostragem adequada; o seed não contém limiar técnico.","en":"Use appropriate sampling; the seed contains no technical threshold."}','60000000-0000-4000-8000-000000000003','51000000-0000-4000-8000-000000000001','53000000-0000-4000-8000-000000000001','PUBLISHED',CURRENT_TIMESTAMP,repeat('d',64),'a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111','a1111111-1111-4111-8111-111111111111',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP)
ON CONFLICT (id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Rich demo field, crop cycle and scouting session
-- ---------------------------------------------------------------------------

INSERT INTO mipd.fields (
    id,
    organization_id,
    jurisdiction_code,
    crop_code,
    season_code,
    external_code,
    name,
    emergence_at,
    timezone,
    area_hectares,
    registration_status,
    description_i18n,
    metadata,
    created_by
)
VALUES (
    '5d000000-0000-4000-8000-000000000001',
    'b2222222-2222-4222-8222-222222222222',
    'BR',
    'COTTON',
    'PERMANENT',
    'TALHAO-DEMO-01',
    'Talhão Horizonte — Demo',
    NULL,
    'America/Sao_Paulo',
    52.5,
    'ACTIVE',
    '{"pt-BR":"Talhão demonstrativo para a vitrine do produto.","en":"Demonstration field for the product showcase."}',
    '{"demonstration_only":true}',
    'a1111111-1111-4111-8111-111111111111'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO spatial.field_boundaries (
    organization_id,
    id,
    field_id,
    geometry,
    source,
    source_metadata,
    valid_from,
    calculated_area_ha,
    geometry_hash,
    created_by
)
SELECT
    'b2222222-2222-4222-8222-222222222222',
    '5d100000-0000-4000-8000-000000000001',
    '5d000000-0000-4000-8000-000000000001',
    ST_GeomFromText(
        'MULTIPOLYGON(((-45.0000 -15.0000,-44.9950 -15.0000,-44.9950 -14.9950,-45.0000 -14.9950,-45.0000 -15.0000)))',
        4326
    ),
    'DRAWN',
    '{"demonstration_only":true}',
    CURRENT_TIMESTAMP,
    1,
    repeat('0', 64),
    'a1111111-1111-4111-8111-111111111111'
WHERE NOT EXISTS (
    SELECT 1
    FROM spatial.field_boundaries
    WHERE organization_id = 'b2222222-2222-4222-8222-222222222222'
      AND field_id = '5d000000-0000-4000-8000-000000000001'
      AND valid_until IS NULL
);

INSERT INTO tenant.field_crop_cycles (
    organization_id,
    id,
    field_id,
    crop_id,
    cultivar_id,
    technology_stack_id,
    season_code,
    status,
    planting_date,
    emergence_at,
    timezone,
    planned_population_ha,
    row_spacing_m,
    irrigated,
    cultivar_verification,
    stack_verification,
    notes_i18n,
    created_by
)
VALUES (
    'b2222222-2222-4222-8222-222222222222',
    '5e000000-0000-4000-8000-000000000001',
    '5d000000-0000-4000-8000-000000000001',
    '54000000-0000-4000-8000-000000000001',
    '56000000-0000-4000-8000-000000000002',
    '58000000-0000-4000-8000-000000000001',
    '2026/27-DEMO',
    'ACTIVE',
    CURRENT_DATE - 35,
    CURRENT_TIMESTAMP - INTERVAL '30 days',
    'America/Sao_Paulo',
    90000,
    0.90,
    FALSE,
    'VERIFIED',
    'VERIFIED',
    '{"pt-BR":"Ciclo fictício para testar o dashboard.","en":"Fictitious cycle for testing the dashboard."}',
    'a1111111-1111-4111-8111-111111111111'
)
ON CONFLICT (organization_id, id) DO NOTHING;

INSERT INTO spatial.crop_cycle_planting_areas (
    organization_id,
    id,
    crop_cycle_id,
    geometry,
    source,
    source_metadata,
    calculated_area_ha,
    geometry_hash,
    is_primary,
    created_by
)
SELECT
    'b2222222-2222-4222-8222-222222222222',
    '5e100000-0000-4000-8000-000000000001',
    '5e000000-0000-4000-8000-000000000001',
    ST_GeomFromText(
        'MULTIPOLYGON(((-45.0000 -15.0000,-44.9950 -15.0000,-44.9950 -14.9950,-45.0000 -14.9950,-45.0000 -15.0000)))',
        4326
    ),
    'SYSTEM_DERIVED',
    '{"copied_from_field_boundary":true,"demonstration_only":true}',
    1,
    repeat('0', 64),
    TRUE,
    'a1111111-1111-4111-8111-111111111111'
WHERE NOT EXISTS (
    SELECT 1
    FROM spatial.crop_cycle_planting_areas
    WHERE organization_id = 'b2222222-2222-4222-8222-222222222222'
      AND crop_cycle_id = '5e000000-0000-4000-8000-000000000001'
      AND is_primary
);

INSERT INTO tenant.scouting_sessions (
    organization_id,
    id,
    crop_cycle_id,
    status,
    started_at,
    completed_at,
    method_summary,
    weather_snapshot,
    notes_i18n,
    created_by
)
VALUES (
    'b2222222-2222-4222-8222-222222222222',
    '5f000000-0000-4000-8000-000000000001',
    '5e000000-0000-4000-8000-000000000001',
    'COMPLETED',
    CURRENT_TIMESTAMP - INTERVAL '1 day 2 hours',
    CURRENT_TIMESTAMP - INTERVAL '1 day',
    '{"sampling_method":"DEMO_ZIGZAG_FIELD_WALK"}',
    '{"provider":"manual-demo","demonstration_only":true}',
    '{"pt-BR":"Sessão fictícia para demonstrar o scouting universal.","en":"Fictitious session demonstrating universal scouting."}',
    'a1111111-1111-4111-8111-111111111111'
)
ON CONFLICT (organization_id, id) DO NOTHING;

INSERT INTO tenant.scouting_observations (
    organization_id,
    id,
    scouting_session_id,
    biological_target_id,
    sampling_method_id,
    observation_state,
    observed_at,
    point_geometry,
    evidence_metadata,
    notes_i18n,
    created_by
)
VALUES
(
    'b2222222-2222-4222-8222-222222222222',
    '5f100000-0000-4000-8000-000000000001',
    '5f000000-0000-4000-8000-000000000001',
    '5a000000-0000-4000-8000-000000000001',
    '5b000000-0000-4000-8000-000000000001',
    'DETECTED',
    CURRENT_TIMESTAMP - INTERVAL '1 day 1 hour',
    ST_SetSRID(ST_MakePoint(-44.9975, -14.9975), 4326),
    '{"confidence":"DEMO","photo_pending":true}',
    '{"pt-BR":"Observação fictícia.","en":"Fictitious observation."}',
    'a1111111-1111-4111-8111-111111111111'
),
(
    'b2222222-2222-4222-8222-222222222222',
    '5f100000-0000-4000-8000-000000000002',
    '5f000000-0000-4000-8000-000000000001',
    '5a000000-0000-4000-8000-000000000007',
    '5b000000-0000-4000-8000-000000000001',
    'NOT_DETECTED',
    CURRENT_TIMESTAMP - INTERVAL '1 day 30 minutes',
    ST_SetSRID(ST_MakePoint(-44.9965, -14.9965), 4326),
    '{"confidence":"DEMO"}',
    '{"pt-BR":"Observação fictícia.","en":"Fictitious observation."}',
    'a1111111-1111-4111-8111-111111111111'
)
ON CONFLICT (organization_id, id) DO NOTHING;

INSERT INTO tenant.observation_measurements (
    organization_id,
    id,
    observation_id,
    monitoring_metric_id,
    numeric_value,
    sample_count
)
VALUES (
    'b2222222-2222-4222-8222-222222222222',
    '5f200000-0000-4000-8000-000000000001',
    '5f100000-0000-4000-8000-000000000001',
    '5c000000-0000-4000-8000-000000000001',
    4.0,
    10
)
ON CONFLICT (organization_id, id) DO NOTHING;

COMMIT;
