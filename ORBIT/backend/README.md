# ORBIT backend

Run from this directory after installing requirements.

~~~sh
python -m uvicorn app.main:app --reload
python -m pytest -q
python -m checks.live_catalog
~~~

The default repository writes to state/orbit.json. Set ORBIT_STATE_FILE to change the path. For PostGIS, provide ORBIT_DATABASE_URL in the process environment and run python -m app.database.migrate before starting the service.

The migration creates the tables and seeds the geographic index. The API uses the local workspace identifier for all favorites and history. Use one process with the file repository.

PlanetDataTransport accepts a caller-owned HTTP client through create_app(planet_client=...). The default app does not supply one. See the root SETUP.md and IMAGERY_SOURCES.md for availability and limitations.
