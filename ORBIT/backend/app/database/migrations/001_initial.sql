CREATE EXTENSION IF NOT EXISTS postgis;
CREATE TABLE IF NOT EXISTS schema_migrations (
    version text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS users (
    id text PRIMARY KEY, created timestamptz NOT NULL DEFAULT now()
);
INSERT INTO users(id) VALUES ('local') ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS geographic_locations (
    id text PRIMARY KEY, name text NOT NULL, kind text NOT NULL,
    location geography(Point,4326), payload jsonb NOT NULL
);
CREATE INDEX IF NOT EXISTS geographic_locations_location ON geographic_locations USING gist(location);
CREATE TABLE IF NOT EXISTS saved_places (
    user_id text NOT NULL REFERENCES users(id), id text NOT NULL, kind text NOT NULL,
    label text NOT NULL, payload jsonb NOT NULL, created timestamptz NOT NULL,
    location geography(Point,4326), PRIMARY KEY(user_id,id)
);
CREATE INDEX IF NOT EXISTS saved_places_location ON saved_places USING gist(location);
CREATE TABLE IF NOT EXISTS imagery_metadata (
    provider text NOT NULL, item_id text NOT NULL, acquired timestamptz NOT NULL,
    processed timestamptz, gsd double precision, cloud double precision,
    footprint geometry(Geometry,4326), payload jsonb NOT NULL, PRIMARY KEY(provider,item_id)
);
CREATE INDEX IF NOT EXISTS imagery_metadata_footprint ON imagery_metadata USING gist(footprint);
CREATE INDEX IF NOT EXISTS imagery_metadata_acquired ON imagery_metadata(acquired);
CREATE TABLE IF NOT EXISTS search_history (
    user_id text NOT NULL REFERENCES users(id), place_id text NOT NULL, visited timestamptz NOT NULL,
    payload jsonb NOT NULL, PRIMARY KEY(user_id,place_id)
);
CREATE TABLE IF NOT EXISTS provider_configuration (
    provider text PRIMARY KEY, enabled boolean NOT NULL DEFAULT false, options jsonb NOT NULL DEFAULT '{}'
);

