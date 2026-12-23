import json
from pathlib import Path
from threading import Lock
from ..schemas import Favorite, HistoryEntry, Imagery

class LocalRepository:
    """Single local workspace. Writes replace the state file atomically."""
    def __init__(self, path: Path):
        self.path = path
        self.lock = Lock()

    def _read(self):
        if not self.path.exists():
            return {"favorites": {}, "history": []}
        return json.loads(self.path.read_text(encoding="utf-8"))

    def _write(self, state):
        self.path.parent.mkdir(parents=True, exist_ok=True)
        temporary = self.path.with_suffix(self.path.suffix + ".tmp")
        temporary.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")
        temporary.replace(self.path)

    def favorites(self):
        with self.lock:
            return [Favorite.model_validate(x) for x in self._read()["favorites"].values()]

    def save_favorite(self, favorite: Favorite):
        with self.lock:
            data = self._read()
            data["favorites"][favorite.id] = favorite.model_dump(mode="json")
            self._write(data)
        return favorite

    def delete_favorite(self, identifier):
        with self.lock:
            data = self._read()
            removed = data["favorites"].pop(identifier, None)
            self._write(data)
            return removed is not None

    def history(self):
        with self.lock:
            return [HistoryEntry.model_validate(x) for x in self._read()["history"]]

    def add_history(self, entry):
        with self.lock:
            data = self._read()
            data["history"] = [entry.model_dump(mode="json")] + [
                x for x in data["history"] if x["place"]["id"] != entry.place.id]
            data["history"] = data["history"][:100]
            self._write(data)
        return entry

    def clear_history(self):
        with self.lock:
            data = self._read()
            data["history"] = []
            self._write(data)

    def store_images(self, images: list[Imagery]):
        if not images:
            return
        with self.lock:
            data = self._read()
            metadata = data.setdefault("images", {})
            for image in images:
                metadata[image.provider + ":" + image.id] = image.model_dump(mode="json")
            data["images"] = dict(list(metadata.items())[-500:])
            self._write(data)

class PostgresRepository:
    """PostGIS-backed repository for the local workspace."""
    def __init__(self, dsn):
        self.dsn = dsn

    def connection(self):
        import psycopg
        return psycopg.connect(self.dsn)

    def favorites(self):
        with self.connection() as c:
            rows = c.execute("SELECT payload FROM saved_places WHERE user_id = %s ORDER BY created DESC", ("local",)).fetchall()
        return [Favorite.model_validate(row[0]) for row in rows]

    def save_favorite(self, favorite):
        from psycopg.types.json import Jsonb
        lat = favorite.place.latitude if favorite.place else None
        lon = favorite.place.longitude if favorite.place else None
        with self.connection() as c:
            c.execute("""INSERT INTO saved_places(user_id,id,kind,label,payload,created,location)
                VALUES (%s,%s,%s,%s,%s,%s,CASE WHEN %s::float8 IS NULL THEN NULL
                ELSE ST_SetSRID(ST_MakePoint(%s,%s),4326)::geography END)
                ON CONFLICT(user_id,id) DO UPDATE SET kind=EXCLUDED.kind,label=EXCLUDED.label,
                payload=EXCLUDED.payload,created=EXCLUDED.created,location=EXCLUDED.location""",
                ("local",favorite.id,favorite.kind,favorite.label,Jsonb(favorite.model_dump(mode="json")),
                 favorite.created,lat,lon,lat))
        return favorite

    def delete_favorite(self, identifier):
        with self.connection() as c:
            return c.execute("DELETE FROM saved_places WHERE user_id=%s AND id=%s", ("local",identifier)).rowcount > 0

    def history(self):
        with self.connection() as c:
            rows = c.execute("SELECT payload FROM search_history WHERE user_id=%s ORDER BY visited DESC LIMIT 100", ("local",)).fetchall()
        return [HistoryEntry.model_validate(row[0]) for row in rows]

    def add_history(self, entry):
        from psycopg.types.json import Jsonb
        with self.connection() as c:
            c.execute("""INSERT INTO search_history(user_id,place_id,visited,payload) VALUES (%s,%s,%s,%s)
                ON CONFLICT(user_id,place_id) DO UPDATE SET visited=EXCLUDED.visited,payload=EXCLUDED.payload""",
                ("local",entry.place.id,entry.visited,Jsonb(entry.model_dump(mode="json"))))
        return entry

    def clear_history(self):
        with self.connection() as c:
            c.execute("DELETE FROM search_history WHERE user_id=%s", ("local",))

    def store_images(self, images):
        from psycopg.types.json import Jsonb
        with self.connection() as c:
            for image in images:
                b = image.bounds
                polygons = [[[[p.west,p.south],[p.east,p.south],[p.east,p.north],
                              [p.west,p.north],[p.west,p.south]]] for p in b.parts()]
                geometry = json.dumps({"type":"MultiPolygon","coordinates":polygons})
                c.execute("""INSERT INTO imagery_metadata(provider,item_id,acquired,processed,gsd,cloud,footprint,payload)
                    VALUES (%s,%s,%s,%s,%s,%s,ST_SetSRID(ST_GeomFromGeoJSON(%s),4326),%s)
                    ON CONFLICT(provider,item_id) DO UPDATE SET payload=EXCLUDED.payload,
                    acquired=EXCLUDED.acquired,processed=EXCLUDED.processed,gsd=EXCLUDED.gsd,
                    cloud=EXCLUDED.cloud,footprint=EXCLUDED.footprint""",
                    (image.provider,image.id,image.acquired,image.processed,image.gsd,image.cloud,
                     geometry,Jsonb(image.model_dump(mode="json"))))

    def nearby(self, lat, lon, radius, limit):
        with self.connection() as c:
            rows = c.execute("""SELECT payload FROM geographic_locations
                WHERE ST_DWithin(location,ST_SetSRID(ST_MakePoint(%s,%s),4326)::geography,%s)
                ORDER BY ST_Distance(location,ST_SetSRID(ST_MakePoint(%s,%s),4326)::geography)
                LIMIT %s""", (lon,lat,radius,lon,lat,limit)).fetchall()
        from ..schemas import Place
        return [Place.model_validate(row[0]) for row in rows]

    def seed_locations(self, places):
        from psycopg.types.json import Jsonb
        with self.connection() as c:
            for p in places:
                c.execute("""INSERT INTO geographic_locations(id,name,kind,location,payload)
                    VALUES (%s,%s,%s,ST_SetSRID(ST_MakePoint(%s,%s),4326)::geography,%s)
                    ON CONFLICT(id) DO UPDATE SET name=EXCLUDED.name,kind=EXCLUDED.kind,
                    location=EXCLUDED.location,payload=EXCLUDED.payload""",
                    (p.id,p.name,p.kind,p.longitude,p.latitude,Jsonb(p.model_dump(mode="json"))))

