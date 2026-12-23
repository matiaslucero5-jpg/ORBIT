# ORBIT

Explore Earth. See the difference.

ORBIT 1.0.0 is a native iPhone satellite exploration app with a SwiftUI interface, an interactive SceneKit geographic globe, optional Mapbox layers, and real Sentinel-2 catalog previews. It includes a FastAPI service with optional PostGIS storage and a Planet Data API integration boundary.

## What works

- Rotate, zoom, inspect coordinates, search, and navigate the globe.
- Browse cities, countries, and natural landmarks. Search also supports coordinates and Apple MapKit place and address results when available.
- Search the public Copernicus Sentinel-2 catalog by area, date range, and cloud cover. Inspect acquisition metadata and compare actual catalog previews.
- Save and organize places and image references locally.
- Switch between Argentine Spanish and English.
- Run the backend locally with file persistence or use its PostGIS repository.

The offline globe is a geographic illustration derived from Natural Earth. Mapbox layers require vendor access. Planet requires a configured backend and appropriate commercial access. The included Planet transport accepts a caller-supplied HTTP client and has not been verified against a commercial account.

## Repository

- ios/ORBIT.xcodeproj — shared Xcode project and scheme
- ios/ORBIT — application sources and resources
- ios/ORBITTests and ios/ORBITUITests — XCTest targets
- backend — FastAPI app, migrations, data, tests, and live catalog check
- ci — Xcode and simulator selection scripts
- .github/workflows/ios.yml — macOS build, test, and archive jobs
- tools — optional asset generation

## Start here

See [SETUP.md](SETUP.md) for local execution and tests, [ARCHITECTURE.md](ARCHITECTURE.md) for the design, and [API.md](API.md) for endpoints. [IMAGERY_SOURCES.md](IMAGERY_SOURCES.md) describes sources and limitations. [PRIVACY.md](PRIVACY.md) describes data flows. [VALIDATION.md](VALIDATION.md) records actual checks. [FILES.md](FILES.md) lists the created files.

## Validation status

The backend test suite and a live Copernicus catalog and preview check were run on Windows. Swift syntax and project structure were parsed locally. Xcode, iOS SDKs, and simulators were unavailable in that environment, so native compilation, UI tests, Mapbox rendering, and archive generation remain unverified. The GitHub workflow is provided for macOS validation. No IPA or compiled app is included.

The backend uses a single local workspace. Multi-user deployment, commercial entitlement handling, and operational deployment work remain outside the verified implementation.
