# Architecture

## iOS

SwiftUI owns navigation and presentation. OrbitStore holds the selected place, camera commands, language, saved items, and search history. Persistence is injected through OrbitPersistence. The default implementation stores Codable records in UserDefaults.

The globe has two renderers. OfflineGlobe uses a textured SceneKit sphere built from geographic coordinates. It supports pan, pinch, hit testing, markers, and animated camera commands. The illustration uses Natural Earth boundaries. MapboxGlobe provides the optional Mapbox Maps SDK view, globe projection, standard and satellite styles, a marker, tap inspection, and camera transitions. Camera events update a non-observable reference so high-frequency updates do not redraw the application.

PlaceSearchService combines the bundled geographic index with MapKit local search. Search requests are debounced and cancelled by the search sheet. LocationService requests foreground location only after the location button is pressed.

ImageryProvider separates catalog access from the timeline. CopernicusImageryProvider calls the public STAC endpoint directly and caches recent searches in an actor. BackendImageryProvider requests Planet results from an ORBIT backend when one is configured. Image previews are decoded from response bytes and cached in memory.

The ranker combines recency, cloud cover, source resolution, bounding-box coverage, preview availability, and a configurable provider reliability estimate. Coverage is an approximation based on bounding boxes. The default reliability values are heuristics, not measured service guarantees.

## Backend

FastAPI exposes typed search, location, history, favorite, and provider endpoints. The default repository persists one local workspace in a JSON file. The optional PostGIS repository stores places, metadata, and history, with spatial indexes for nearby queries. Migrations also seed the geographic index.

The Copernicus adapter uses the public STAC search and item APIs. The Planet adapter builds Data API queries and parses item metadata. PlanetDataTransport accepts a caller-owned HTTP client. The default application has no Planet client and reports that provider as unavailable.

## Comparison

The comparison screen uses two real provider previews. Side-by-side and slider views use the same images. Preview framing is not guaranteed to match. The app warns about registration and differences in source bounds, provider, or GSD. A catalog thumbnail is not a georeferenced raster.

## Boundaries

The Mapbox satellite basemap is a mosaic. ORBIT does not assign a catalog acquisition date or GSD to it. Selecting a catalog reference centers its geographic area and displays that reference's timestamp. The reference preview remains available in the timeline and detail screen.
