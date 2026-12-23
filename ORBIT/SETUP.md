# Setup

## iPhone app

Use a Mac with Xcode 16 or newer and an installed iOS simulator. Open ios/ORBIT.xcodeproj, select the shared ORBIT scheme, and choose an iPhone simulator. The deployment target is iOS 16. The project pins the Mapbox Maps SDK 11.37.1 binary package, which declares iOS 14 as its minimum.

Xcode resolves the Swift Package dependency. Build and run the scheme. The geographic globe and public Copernicus search work without Mapbox or Planet access. MapKit search requires network access for results beyond the bundled index.

Mapbox styles require a valid vendor token and Mapbox access. The app selects the offline globe when the expected Mapbox configuration is absent. Consult the [Mapbox iOS installation guide](https://docs.mapbox.com/ios/maps/guides/install/) for the vendor's configuration requirements. Mapbox rendering has not been tested with a live account.

## Backend

Use Python 3.12 or newer. From the backend directory, create an environment and install the dependencies.

~~~sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python -m uvicorn app.main:app --reload
~~~

The local API is available at http://127.0.0.1:8000 and its OpenAPI documentation at http://127.0.0.1:8000/docs. The default state file is backend/state/orbit.json. ORBIT_STATE_FILE can select another path.

## PostGIS

Provide a PostgreSQL database with PostGIS available. Set ORBIT_DATABASE_URL in the backend process environment, then run the migration from the backend directory.

~~~sh
python -m app.database.migrate
~~~

The migration creates the schema and seeds the bundled geographic index. Start the API with the same environment. The PostGIS path has not been tested against a running database in this workspace.

## Planet

Planet access requires an appropriate commercial account and data entitlement. PlanetDataTransport accepts a caller-owned HTTP client through create_app(planet_client=...). The default application leaves Planet unavailable. The integration does not establish or verify commercial access by itself.

For an app deployment that uses Planet, expose the configured ORBIT backend and set the optional ORBITBackendURL application property to its HTTPS base URL. The app then sends Planet searches and preview requests to that backend. The URL alone does not enable the provider.

## Tests

~~~sh
python -m pytest -q
python -m checks.live_catalog
~~~

The first command uses test fixtures and does not require external accounts. The second queries the live Copernicus catalog and checks a returned preview.

For native tests, use Xcode Test with the ORBIT scheme. The UI test target uses the bundled search index and avoids automatic catalog requests. The location-denial test requires an iPhone simulator that can present the system permission alert.

## GitHub Actions

The workflow selects an installed stable Xcode version and an available iPhone simulator. Separate jobs build and archive the simulator application, run unit tests, and run UI tests with a time limit. The archive job is independent of UI tests.

The workflow uploads a simulator archive when the archive step succeeds. It does not produce an installable device IPA. No workflow run or artifact upload was verified in this workspace.
