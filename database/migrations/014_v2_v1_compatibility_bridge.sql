-- AgriSentry - Cotton
-- V2 Part 2 / Migration 014
-- Read-only compatibility bridge from V1 schema to V2 bounded contexts

BEGIN;

-- -------------------------------------------------------------------------
-- IAM facade
-- -------------------------------------------------------------------------

CREATE VIEW iam.current_user
WITH (security_barrier = TRUE)
AS
SELECT
    user_record.id,
    user_record.email,
    user_record.full_name,
    user_record.preferred_locale,
    user_record.is_active,
    user_record.created_at,
    user_record.updated_at
FROM mipd.users AS user_record
WHERE user_record.id = shared.current_user_id();

CREATE VIEW iam.current_organization
WITH (security_barrier = TRUE)
AS
SELECT
    organization.id,
    organization.slug,
    organization.name,
    organization.default_locale,
    organization.default_timezone,
    organization.jurisdiction_code,
    organization.is_active,
    organization.created_at,
    organization.updated_at
FROM mipd.organizations AS organization
WHERE organization.id = shared.current_organization_id();

CREATE VIEW iam.current_membership
WITH (security_barrier = TRUE)
AS
SELECT
    membership.organization_id,
    membership.user_id,
    membership.role,
    membership.joined_at
FROM mipd.organization_members AS membership
WHERE membership.organization_id = shared.current_organization_id()
  AND membership.user_id = shared.current_user_id();

-- -------------------------------------------------------------------------
-- Tenant-scoped V1 operational facade
-- -------------------------------------------------------------------------

CREATE VIEW tenant.v1_fields
WITH (security_barrier = TRUE)
AS
SELECT
    field.id,
    field.organization_id,
    field.jurisdiction_code,
    field.crop_code,
    field.season_code,
    field.external_code,
    field.name,
    field.emergence_at,
    field.timezone,
    field.area_hectares,
    field.is_active,
    field.created_by,
    field.created_at,
    field.updated_at
FROM mipd.fields AS field
WHERE field.organization_id = shared.current_organization_id();

-- -------------------------------------------------------------------------
-- Shared/public V1 catalog facade
-- -------------------------------------------------------------------------

CREATE VIEW agronomy.v1_weed_species
WITH (security_barrier = TRUE)
AS
SELECT
    weed.id,
    weed.scientific_name,
    weed.common_names_i18n,
    weed.descriptions_i18n,
    weed.growth_class,
    weed.eppo_code,
    weed.is_active,
    weed.created_at,
    weed.updated_at
FROM mipd.weed_species AS weed;

CREATE VIEW agronomy.v1_crop_stages
WITH (security_barrier = TRUE)
AS
SELECT
    stage.id,
    stage.jurisdiction_code,
    stage.crop_code,
    stage.stage_code,
    stage.names_i18n,
    stage.descriptions_i18n,
    stage.dae_start,
    stage.dae_end,
    stage.display_order,
    stage.is_active,
    stage.created_at,
    stage.updated_at
FROM mipd.crop_stages AS stage;

CREATE VIEW catalog.v1_active_ingredients
WITH (security_barrier = TRUE)
AS
SELECT
    ingredient.id,
    ingredient.canonical_name,
    ingredient.display_names_i18n,
    ingredient.descriptions_i18n,
    ingredient.chemical_group_id,
    ingredient.mechanism_of_action_id,
    ingredient.cas_number,
    ingredient.is_active,
    ingredient.created_at,
    ingredient.updated_at
FROM mipd.active_ingredients AS ingredient;

CREATE VIEW catalog.v1_mechanisms_of_action
WITH (security_barrier = TRUE)
AS
SELECT
    mechanism.id,
    mechanism.hrac_code,
    mechanism.wssa_code,
    mechanism.names_i18n,
    mechanism.descriptions_i18n,
    mechanism.is_active,
    mechanism.created_at,
    mechanism.updated_at
FROM mipd.mechanisms_of_action AS mechanism;

-- -------------------------------------------------------------------------
-- Grants
-- -------------------------------------------------------------------------

GRANT USAGE ON SCHEMA iam
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

GRANT SELECT
    ON iam.current_user,
       iam.current_organization,
       iam.current_membership,
       tenant.v1_fields,
       agronomy.v1_weed_species,
       agronomy.v1_crop_stages,
       catalog.v1_active_ingredients,
       catalog.v1_mechanisms_of_action
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

GRANT SELECT
    ON agronomy.v1_weed_species,
       agronomy.v1_crop_stages,
       catalog.v1_active_ingredients,
       catalog.v1_mechanisms_of_action
    TO agrisentry_catalog_editor;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '014_v2_v1_compatibility_bridge',
    'Read-only V1 compatibility views exposed through V2 bounded-context schemas'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
