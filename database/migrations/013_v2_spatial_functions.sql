-- AgriSentry - Cotton
-- V2 Part 2 / Migration 013
-- Authoritative PostGIS helpers for WGS 84 polygons

BEGIN;

CREATE OR REPLACE FUNCTION spatial.normalize_multipolygon(
    input_geometry GEOMETRY
)
RETURNS public.geometry(MultiPolygon, 4326)
LANGUAGE plpgsql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
DECLARE
    normalized GEOMETRY;
BEGIN
    IF ST_SRID(input_geometry) = 0 THEN
        RAISE EXCEPTION
            'Geometry has no SRID; WGS 84 (EPSG:4326) is required'
            USING ERRCODE = '22023';
    END IF;

    IF ST_SRID(input_geometry) <> 4326 THEN
        RAISE EXCEPTION
            'Unexpected SRID %, expected 4326',
            ST_SRID(input_geometry)
            USING ERRCODE = '22023';
    END IF;

    normalized := ST_Multi(
        ST_CollectionExtract(
            ST_MakeValid(ST_Force2D(input_geometry)),
            3
        )
    );

    IF normalized IS NULL OR ST_IsEmpty(normalized) THEN
        RAISE EXCEPTION
            'Geometry does not contain a valid polygon'
            USING ERRCODE = '22023';
    END IF;

    IF NOT ST_IsValid(normalized) THEN
        RAISE EXCEPTION
            'Geometry remains invalid after normalization: %',
            ST_IsValidReason(normalized)
            USING ERRCODE = '22023';
    END IF;

    RETURN normalized::public.geometry(MultiPolygon, 4326);
END;
$$;

CREATE OR REPLACE FUNCTION spatial.area_hectares(
    input_geometry GEOMETRY
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
DECLARE
    normalized public.geometry(MultiPolygon, 4326);
BEGIN
    normalized := spatial.normalize_multipolygon(input_geometry);

    RETURN round(
        (
            ST_Area(normalized::GEOGRAPHY, TRUE)
            / 10000.0
        )::NUMERIC,
        6
    );
END;
$$;

CREATE OR REPLACE FUNCTION spatial.minimum_distance_meters(
    first_geometry GEOMETRY,
    second_geometry GEOMETRY
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
DECLARE
    first_normalized public.geometry(MultiPolygon, 4326);
    second_normalized public.geometry(MultiPolygon, 4326);
BEGIN
    first_normalized := spatial.normalize_multipolygon(first_geometry);
    second_normalized := spatial.normalize_multipolygon(second_geometry);

    RETURN round(
        ST_Distance(
            first_normalized::GEOGRAPHY,
            second_normalized::GEOGRAPHY,
            TRUE
        )::NUMERIC,
        3
    );
END;
$$;

CREATE OR REPLACE FUNCTION spatial.within_distance_meters(
    first_geometry GEOMETRY,
    second_geometry GEOMETRY,
    maximum_distance_meters NUMERIC
)
RETURNS BOOLEAN
LANGUAGE plpgsql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
DECLARE
    first_normalized public.geometry(MultiPolygon, 4326);
    second_normalized public.geometry(MultiPolygon, 4326);
BEGIN
    IF maximum_distance_meters < 0 THEN
        RAISE EXCEPTION
            'Maximum distance cannot be negative'
            USING ERRCODE = '22023';
    END IF;

    first_normalized := spatial.normalize_multipolygon(first_geometry);
    second_normalized := spatial.normalize_multipolygon(second_geometry);

    RETURN ST_DWithin(
        first_normalized::GEOGRAPHY,
        second_normalized::GEOGRAPHY,
        maximum_distance_meters::DOUBLE PRECISION,
        TRUE
    );
END;
$$;

CREATE OR REPLACE FUNCTION spatial.intersection_area_hectares(
    first_geometry GEOMETRY,
    second_geometry GEOMETRY
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
DECLARE
    first_normalized public.geometry(MultiPolygon, 4326);
    second_normalized public.geometry(MultiPolygon, 4326);
    intersection_geometry GEOMETRY;
BEGIN
    first_normalized := spatial.normalize_multipolygon(first_geometry);
    second_normalized := spatial.normalize_multipolygon(second_geometry);

    IF NOT ST_Intersects(first_normalized, second_normalized) THEN
        RETURN 0;
    END IF;

    intersection_geometry := ST_CollectionExtract(
        ST_MakeValid(
            ST_Intersection(
                first_normalized,
                second_normalized
            )
        ),
        3
    );

    IF intersection_geometry IS NULL OR ST_IsEmpty(intersection_geometry) THEN
        RETURN 0;
    END IF;

    RETURN round(
        (
            ST_Area(intersection_geometry::GEOGRAPHY, TRUE)
            / 10000.0
        )::NUMERIC,
        6
    );
END;
$$;

CREATE OR REPLACE FUNCTION spatial.coverage_percentage(
    covered_geometry GEOMETRY,
    reference_geometry GEOMETRY
)
RETURNS NUMERIC
LANGUAGE plpgsql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
DECLARE
    reference_area NUMERIC;
    covered_area NUMERIC;
BEGIN
    reference_area := spatial.area_hectares(reference_geometry);

    IF reference_area <= 0 THEN
        RAISE EXCEPTION
            'Reference geometry has zero area'
            USING ERRCODE = '22023';
    END IF;

    covered_area := spatial.intersection_area_hectares(
        covered_geometry,
        reference_geometry
    );

    RETURN round(
        LEAST(100, GREATEST(0, covered_area / reference_area * 100)),
        4
    );
END;
$$;

COMMENT ON FUNCTION spatial.area_hectares(GEOMETRY) IS
    'Authoritative spheroidal area calculation in hectares for valid EPSG:4326 polygons.';
COMMENT ON FUNCTION spatial.minimum_distance_meters(GEOMETRY, GEOMETRY) IS
    'Minimum spheroidal distance in meters between two EPSG:4326 polygonal geometries.';
COMMENT ON FUNCTION spatial.within_distance_meters(GEOMETRY, GEOMETRY, NUMERIC) IS
    'Spheroidal distance predicate for validated geometry pairs; indexed table queries should call ST_DWithin directly.';

GRANT EXECUTE
    ON FUNCTION spatial.normalize_multipolygon(GEOMETRY),
       spatial.area_hectares(GEOMETRY),
       spatial.minimum_distance_meters(GEOMETRY, GEOMETRY),
       spatial.within_distance_meters(GEOMETRY, GEOMETRY, NUMERIC),
       spatial.intersection_area_hectares(GEOMETRY, GEOMETRY),
       spatial.coverage_percentage(GEOMETRY, GEOMETRY)
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '013_v2_spatial_functions',
    'PostGIS normalization, spheroidal area, distance, intersection and coverage helpers'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
