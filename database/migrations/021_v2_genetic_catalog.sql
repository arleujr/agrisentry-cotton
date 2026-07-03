BEGIN;

CREATE TABLE catalog.companies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    canonical_name VARCHAR(255) NOT NULL,
    country_code CHAR(2),
    website_url TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_companies_name CHECK (btrim(canonical_name) <> ''),
    CONSTRAINT ck_companies_country CHECK (country_code IS NULL OR country_code ~ '^[A-Z]{2}$'),
    CONSTRAINT ck_companies_website CHECK (website_url IS NULL OR website_url ~ '^https?://')
);
CREATE UNIQUE INDEX uq_companies_name_ci ON catalog.companies(lower(canonical_name));
CREATE TRIGGER trg_companies_updated_at BEFORE UPDATE ON catalog.companies
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();


CREATE TABLE catalog.company_revisions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id         UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    catalog_release_id   UUID,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    trade_names_i18n JSONB,
        descriptions_i18n JSONB,
    source_document_id   UUID,
    valid_from           TIMESTAMPTZ,
    valid_until          TIMESTAMPTZ,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_company_revisions_entity
        FOREIGN KEY (company_id) REFERENCES catalog.companies(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_company_revisions_release
        FOREIGN KEY (catalog_release_id) REFERENCES catalog.catalog_releases(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_company_revisions_source
        FOREIGN KEY (source_document_id) REFERENCES integration.source_documents(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_company_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_company_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_company_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_company_revisions_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_company_revisions_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_company_revisions_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
    ,
    CONSTRAINT ck_company_revisions_trade_names CHECK (
        trade_names_i18n IS NULL OR shared.is_valid_i18n_text(trade_names_i18n)
    ),
    CONSTRAINT ck_company_revisions_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    )
,
    CONSTRAINT uq_company_revisions_number UNIQUE (company_id, revision_number),
    CONSTRAINT uq_company_revisions_release UNIQUE (catalog_release_id, company_id)
);

CREATE TRIGGER trg_company_revisions_updated_at
BEFORE UPDATE ON catalog.company_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_company_revisions_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.company_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();

CREATE TRIGGER trg_company_revisions_immutable
BEFORE UPDATE OR DELETE ON catalog.company_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();


CREATE TABLE catalog.crops (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(50) NOT NULL UNIQUE,
    scientific_name VARCHAR(255),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_crops_code CHECK (code ~ '^[A-Z][A-Z0-9_]*$'),
    CONSTRAINT ck_crops_scientific_name CHECK (
        scientific_name IS NULL OR btrim(scientific_name) <> ''
    )
);
CREATE TRIGGER trg_crops_updated_at BEFORE UPDATE ON catalog.crops
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();


CREATE TABLE catalog.crop_revisions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_id         UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    catalog_release_id   UUID,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    names_i18n JSONB NOT NULL,
        descriptions_i18n JSONB,
    source_document_id   UUID,
    valid_from           TIMESTAMPTZ,
    valid_until          TIMESTAMPTZ,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_crop_revisions_entity
        FOREIGN KEY (crop_id) REFERENCES catalog.crops(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_crop_revisions_release
        FOREIGN KEY (catalog_release_id) REFERENCES catalog.catalog_releases(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_crop_revisions_source
        FOREIGN KEY (source_document_id) REFERENCES integration.source_documents(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_crop_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_crop_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_crop_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_crop_revisions_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_crop_revisions_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_crop_revisions_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
    ,
    CONSTRAINT ck_crop_revisions_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_crop_revisions_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    )
,
    CONSTRAINT uq_crop_revisions_number UNIQUE (crop_id, revision_number),
    CONSTRAINT uq_crop_revisions_release UNIQUE (catalog_release_id, crop_id)
);

CREATE TRIGGER trg_crop_revisions_updated_at
BEFORE UPDATE ON catalog.crop_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_crop_revisions_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.crop_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();

CREATE TRIGGER trg_crop_revisions_immutable
BEFORE UPDATE OR DELETE ON catalog.crop_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();


CREATE TABLE catalog.cultivars (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_id UUID NOT NULL,
    canonical_denomination VARCHAR(255) NOT NULL,
    internal_code VARCHAR(100),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_cultivars_crop FOREIGN KEY (crop_id)
        REFERENCES catalog.crops(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_cultivars_name CHECK (btrim(canonical_denomination) <> ''),
    CONSTRAINT ck_cultivars_code CHECK (
        internal_code IS NULL OR internal_code ~ '^[A-Za-z0-9][A-Za-z0-9._/-]*$'
    ),
    CONSTRAINT uq_cultivars_crop_name UNIQUE (crop_id, canonical_denomination)
);
CREATE INDEX ix_cultivars_crop ON catalog.cultivars(crop_id, canonical_denomination);
CREATE TRIGGER trg_cultivars_updated_at BEFORE UPDATE ON catalog.cultivars
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();


CREATE TABLE catalog.cultivar_revisions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cultivar_id         UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    catalog_release_id   UUID,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    descriptions_i18n JSONB,
        maturity_group VARCHAR(100),
        cycle_days_min INTEGER,
        cycle_days_max INTEGER,
        plant_architecture_i18n JSONB,
        growth_habit_i18n JSONB,
        agronomic_profile JSONB NOT NULL DEFAULT '{}'::JSONB,
        fiber_profile JSONB NOT NULL DEFAULT '{}'::JSONB,
    source_document_id   UUID,
    valid_from           TIMESTAMPTZ,
    valid_until          TIMESTAMPTZ,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_cultivar_revisions_entity
        FOREIGN KEY (cultivar_id) REFERENCES catalog.cultivars(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_revisions_release
        FOREIGN KEY (catalog_release_id) REFERENCES catalog.catalog_releases(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_revisions_source
        FOREIGN KEY (source_document_id) REFERENCES integration.source_documents(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_cultivar_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_cultivar_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_cultivar_revisions_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_cultivar_revisions_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_cultivar_revisions_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
    ,
    CONSTRAINT ck_cultivar_revisions_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_cultivar_revisions_architecture CHECK (
        plant_architecture_i18n IS NULL OR shared.is_valid_i18n_text(plant_architecture_i18n)
    ),
    CONSTRAINT ck_cultivar_revisions_growth_habit CHECK (
        growth_habit_i18n IS NULL OR shared.is_valid_i18n_text(growth_habit_i18n)
    ),
    CONSTRAINT ck_cultivar_revisions_cycle CHECK (
        (cycle_days_min IS NULL OR cycle_days_min > 0)
        AND (cycle_days_max IS NULL OR cycle_days_max > 0)
        AND (cycle_days_min IS NULL OR cycle_days_max IS NULL OR cycle_days_max >= cycle_days_min)
    ),
    CONSTRAINT ck_cultivar_revisions_profiles CHECK (
        jsonb_typeof(agronomic_profile) = 'object'
        AND jsonb_typeof(fiber_profile) = 'object'
    )
,
    CONSTRAINT uq_cultivar_revisions_number UNIQUE (cultivar_id, revision_number),
    CONSTRAINT uq_cultivar_revisions_release UNIQUE (catalog_release_id, cultivar_id)
);

CREATE TRIGGER trg_cultivar_revisions_updated_at
BEFORE UPDATE ON catalog.cultivar_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_cultivar_revisions_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.cultivar_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();

CREATE TRIGGER trg_cultivar_revisions_immutable
BEFORE UPDATE OR DELETE ON catalog.cultivar_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();


CREATE TABLE catalog.cultivar_registrations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cultivar_id UUID NOT NULL,
    jurisdiction_code VARCHAR(32) NOT NULL,
    authority_code VARCHAR(100) NOT NULL,
    registration_number VARCHAR(150) NOT NULL,
    registration_status catalog.registration_status NOT NULL DEFAULT 'UNKNOWN',
    registered_at DATE,
    expires_at DATE,
    source_document_id UUID,
    last_verified_at TIMESTAMPTZ,
    metadata JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_cultivar_registrations_cultivar FOREIGN KEY (cultivar_id)
        REFERENCES catalog.cultivars(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_registrations_jurisdiction FOREIGN KEY (jurisdiction_code)
        REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_registrations_source FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_cultivar_registrations_dates CHECK (
        expires_at IS NULL OR registered_at IS NULL OR expires_at >= registered_at
    ),
    CONSTRAINT ck_cultivar_registrations_metadata CHECK (jsonb_typeof(metadata) = 'object'),
    CONSTRAINT uq_cultivar_registrations_number UNIQUE (
        jurisdiction_code, authority_code, registration_number
    )
);
CREATE TRIGGER trg_cultivar_registrations_updated_at
BEFORE UPDATE ON catalog.cultivar_registrations
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TABLE catalog.cultivar_company_roles (
    cultivar_id UUID NOT NULL,
    company_id UUID NOT NULL,
    role catalog.company_role_type NOT NULL,
    jurisdiction_code VARCHAR(32),
    valid_from DATE NOT NULL DEFAULT DATE '0001-01-01',
    valid_until DATE,
    source_document_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_cultivar_company_roles PRIMARY KEY (
        cultivar_id, company_id, role, valid_from
    ),
    CONSTRAINT fk_cultivar_company_roles_cultivar FOREIGN KEY (cultivar_id)
        REFERENCES catalog.cultivars(id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_cultivar_company_roles_company FOREIGN KEY (company_id)
        REFERENCES catalog.companies(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_company_roles_jurisdiction FOREIGN KEY (jurisdiction_code)
        REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_company_roles_source FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_cultivar_company_roles_dates CHECK (
        valid_until IS NULL OR valid_until >= valid_from
    )
);

CREATE TABLE catalog.cultivar_market_offerings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cultivar_id UUID NOT NULL,
    company_id UUID NOT NULL,
    jurisdiction_code VARCHAR(32) NOT NULL,
    season_code VARCHAR(50),
    region_codes TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    market_status catalog.market_status NOT NULL DEFAULT 'NOT_CONFIRMED',
    source_document_id UUID,
    confirmed_at TIMESTAMPTZ,
    valid_from DATE NOT NULL DEFAULT DATE '0001-01-01',
    valid_until DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_cultivar_offerings_cultivar FOREIGN KEY (cultivar_id)
        REFERENCES catalog.cultivars(id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_cultivar_offerings_company FOREIGN KEY (company_id)
        REFERENCES catalog.companies(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_offerings_jurisdiction FOREIGN KEY (jurisdiction_code)
        REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_cultivar_offerings_source FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_cultivar_offerings_regions CHECK (array_position(region_codes, NULL) IS NULL),
    CONSTRAINT ck_cultivar_offerings_dates CHECK (
        valid_until IS NULL OR valid_until >= valid_from
    )
);
CREATE UNIQUE INDEX uq_cultivar_offerings_scope
ON catalog.cultivar_market_offerings(
    cultivar_id, company_id, jurisdiction_code, COALESCE(season_code,''), valid_from
);
CREATE TRIGGER trg_cultivar_offerings_updated_at
BEFORE UPDATE ON catalog.cultivar_market_offerings
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();


CREATE TABLE catalog.biotech_traits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(100) NOT NULL UNIQUE,
    category catalog.trait_category NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_biotech_traits_code CHECK (code ~ '^[A-Z0-9][A-Z0-9_.-]*$')
);
CREATE TRIGGER trg_biotech_traits_updated_at BEFORE UPDATE ON catalog.biotech_traits
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();


CREATE TABLE catalog.biotech_trait_revisions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trait_id         UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    catalog_release_id   UUID,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    names_i18n JSONB NOT NULL,
        descriptions_i18n JSONB,
        phenotype_i18n JSONB,
    source_document_id   UUID,
    valid_from           TIMESTAMPTZ,
    valid_until          TIMESTAMPTZ,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_biotech_trait_revisions_entity
        FOREIGN KEY (trait_id) REFERENCES catalog.biotech_traits(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_biotech_trait_revisions_release
        FOREIGN KEY (catalog_release_id) REFERENCES catalog.catalog_releases(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_biotech_trait_revisions_source
        FOREIGN KEY (source_document_id) REFERENCES integration.source_documents(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_biotech_trait_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_biotech_trait_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_biotech_trait_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_biotech_trait_revisions_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_biotech_trait_revisions_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_biotech_trait_revisions_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
    ,
    CONSTRAINT ck_trait_revisions_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_trait_revisions_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_trait_revisions_phenotype CHECK (
        phenotype_i18n IS NULL OR shared.is_valid_i18n_text(phenotype_i18n)
    )
,
    CONSTRAINT uq_biotech_trait_revisions_number UNIQUE (trait_id, revision_number),
    CONSTRAINT uq_biotech_trait_revisions_release UNIQUE (catalog_release_id, trait_id)
);

CREATE TRIGGER trg_biotech_trait_revisions_updated_at
BEFORE UPDATE ON catalog.biotech_trait_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_biotech_trait_revisions_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.biotech_trait_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();

CREATE TRIGGER trg_biotech_trait_revisions_immutable
BEFORE UPDATE OR DELETE ON catalog.biotech_trait_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();


CREATE TABLE catalog.biotech_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_code VARCHAR(150) NOT NULL UNIQUE,
    event_type catalog.event_type NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_biotech_events_code CHECK (btrim(event_code) <> '')
);
CREATE TRIGGER trg_biotech_events_updated_at BEFORE UPDATE ON catalog.biotech_events
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();


CREATE TABLE catalog.biotech_event_revisions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id         UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    catalog_release_id   UUID,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    names_i18n JSONB NOT NULL,
        descriptions_i18n JSONB,
        donor_organisms JSONB NOT NULL DEFAULT '[]'::JSONB,
        regulatory_metadata JSONB NOT NULL DEFAULT '{}'::JSONB,
    source_document_id   UUID,
    valid_from           TIMESTAMPTZ,
    valid_until          TIMESTAMPTZ,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_biotech_event_revisions_entity
        FOREIGN KEY (event_id) REFERENCES catalog.biotech_events(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_biotech_event_revisions_release
        FOREIGN KEY (catalog_release_id) REFERENCES catalog.catalog_releases(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_biotech_event_revisions_source
        FOREIGN KEY (source_document_id) REFERENCES integration.source_documents(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_biotech_event_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_biotech_event_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_biotech_event_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_biotech_event_revisions_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_biotech_event_revisions_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_biotech_event_revisions_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
    ,
    CONSTRAINT ck_event_revisions_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_event_revisions_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_event_revisions_donors CHECK (jsonb_typeof(donor_organisms) = 'array'),
    CONSTRAINT ck_event_revisions_metadata CHECK (jsonb_typeof(regulatory_metadata) = 'object')
,
    CONSTRAINT uq_biotech_event_revisions_number UNIQUE (event_id, revision_number),
    CONSTRAINT uq_biotech_event_revisions_release UNIQUE (catalog_release_id, event_id)
);

CREATE TRIGGER trg_biotech_event_revisions_updated_at
BEFORE UPDATE ON catalog.biotech_event_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_biotech_event_revisions_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.biotech_event_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();

CREATE TRIGGER trg_biotech_event_revisions_immutable
BEFORE UPDATE OR DELETE ON catalog.biotech_event_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();


CREATE TABLE catalog.genes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    symbol VARCHAR(150) NOT NULL UNIQUE,
    canonical_name VARCHAR(255),
    donor_organism VARCHAR(255),
    descriptions_i18n JSONB,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_genes_symbol CHECK (btrim(symbol) <> ''),
    CONSTRAINT ck_genes_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    )
);
CREATE TRIGGER trg_genes_updated_at BEFORE UPDATE ON catalog.genes
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TABLE catalog.proteins (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    canonical_name VARCHAR(255) NOT NULL UNIQUE,
    family_name VARCHAR(255),
    descriptions_i18n JSONB,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_proteins_name CHECK (btrim(canonical_name) <> ''),
    CONSTRAINT ck_proteins_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    )
);
CREATE TRIGGER trg_proteins_updated_at BEFORE UPDATE ON catalog.proteins
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TABLE catalog.event_genes (
    event_id UUID NOT NULL,
    gene_id UUID NOT NULL,
    expression_role VARCHAR(100),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(event_id,gene_id),
    FOREIGN KEY(event_id) REFERENCES catalog.biotech_events(id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    FOREIGN KEY(gene_id) REFERENCES catalog.genes(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE catalog.event_proteins (
    event_id UUID NOT NULL,
    protein_id UUID NOT NULL,
    expression_role VARCHAR(100),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(event_id,protein_id),
    FOREIGN KEY(event_id) REFERENCES catalog.biotech_events(id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    FOREIGN KEY(protein_id) REFERENCES catalog.proteins(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);


CREATE TABLE catalog.technology_stacks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(150) NOT NULL UNIQUE,
    owner_company_id UUID,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(owner_company_id) REFERENCES catalog.companies(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_technology_stacks_code CHECK (btrim(code) <> '')
);
CREATE TRIGGER trg_technology_stacks_updated_at
BEFORE UPDATE ON catalog.technology_stacks
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();


CREATE TABLE catalog.technology_stack_revisions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    technology_stack_id         UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    catalog_release_id   UUID,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    names_i18n JSONB NOT NULL,
        descriptions_i18n JSONB,
        stewardship_summary_i18n JSONB,
    source_document_id   UUID,
    valid_from           TIMESTAMPTZ,
    valid_until          TIMESTAMPTZ,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_technology_stack_revisions_entity
        FOREIGN KEY (technology_stack_id) REFERENCES catalog.technology_stacks(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_technology_stack_revisions_release
        FOREIGN KEY (catalog_release_id) REFERENCES catalog.catalog_releases(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_technology_stack_revisions_source
        FOREIGN KEY (source_document_id) REFERENCES integration.source_documents(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_technology_stack_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_technology_stack_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_technology_stack_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_technology_stack_revisions_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_technology_stack_revisions_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_technology_stack_revisions_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
    ,
    CONSTRAINT ck_stack_revisions_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_stack_revisions_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_stack_revisions_stewardship CHECK (
        stewardship_summary_i18n IS NULL OR shared.is_valid_i18n_text(stewardship_summary_i18n)
    )
,
    CONSTRAINT uq_technology_stack_revisions_number UNIQUE (technology_stack_id, revision_number),
    CONSTRAINT uq_technology_stack_revisions_release UNIQUE (catalog_release_id, technology_stack_id)
);

CREATE TRIGGER trg_technology_stack_revisions_updated_at
BEFORE UPDATE ON catalog.technology_stack_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_technology_stack_revisions_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.technology_stack_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();

CREATE TRIGGER trg_technology_stack_revisions_immutable
BEFORE UPDATE OR DELETE ON catalog.technology_stack_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();


CREATE TABLE catalog.technology_stack_events (
    technology_stack_id UUID NOT NULL,
    event_id UUID NOT NULL,
    is_required BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(technology_stack_id,event_id),
    FOREIGN KEY(technology_stack_id) REFERENCES catalog.technology_stacks(id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    FOREIGN KEY(event_id) REFERENCES catalog.biotech_events(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE catalog.technology_stack_traits (
    technology_stack_id UUID NOT NULL,
    trait_id UUID NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(technology_stack_id,trait_id),
    FOREIGN KEY(technology_stack_id) REFERENCES catalog.technology_stacks(id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    FOREIGN KEY(trait_id) REFERENCES catalog.biotech_traits(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE catalog.cultivar_technology_stacks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cultivar_id UUID NOT NULL,
    technology_stack_id UUID NOT NULL,
    jurisdiction_code VARCHAR(32),
    valid_from DATE NOT NULL DEFAULT DATE '0001-01-01',
    valid_until DATE,
    verification_status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    source_document_id UUID,
    verified_by UUID,
    verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(cultivar_id) REFERENCES catalog.cultivars(id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    FOREIGN KEY(technology_stack_id) REFERENCES catalog.technology_stacks(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY(jurisdiction_code) REFERENCES mipd.jurisdictions(code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY(source_document_id) REFERENCES integration.source_documents(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    FOREIGN KEY(verified_by) REFERENCES mipd.users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_cultivar_stacks_dates CHECK (
        valid_until IS NULL OR valid_until >= valid_from
    ),
    CONSTRAINT ck_cultivar_stacks_verification CHECK (
        verification_status NOT IN ('APPROVED','PUBLISHED')
        OR (source_document_id IS NOT NULL AND verified_by IS NOT NULL AND verified_at IS NOT NULL)
    )
);
CREATE UNIQUE INDEX uq_cultivar_stacks_scope
ON catalog.cultivar_technology_stacks(
    cultivar_id,technology_stack_id,COALESCE(jurisdiction_code,''),valid_from
);
CREATE TRIGGER trg_cultivar_stacks_updated_at
BEFORE UPDATE ON catalog.cultivar_technology_stacks
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

GRANT SELECT ON catalog.companies,catalog.crops,catalog.cultivars,
    catalog.cultivar_registrations,catalog.cultivar_company_roles,
    catalog.cultivar_market_offerings,catalog.biotech_traits,
    catalog.biotech_events,catalog.genes,catalog.proteins,
    catalog.event_genes,catalog.event_proteins,catalog.technology_stacks,
    catalog.technology_stack_events,catalog.technology_stack_traits,
    catalog.cultivar_technology_stacks
TO agrisentry_runtime;

GRANT SELECT ON ALL TABLES IN SCHEMA catalog TO agrisentry_worker;
GRANT SELECT,INSERT,UPDATE,DELETE ON ALL TABLES IN SCHEMA catalog
TO agrisentry_catalog_editor, agrisentry_admin;

INSERT INTO audit.schema_migrations(version,description)
VALUES(
    '021_v2_genetic_catalog',
    'Companies, crops, cultivars, registrations, traits, events, genes, proteins and technology stacks'
)
ON CONFLICT(version) DO NOTHING;

COMMIT;
