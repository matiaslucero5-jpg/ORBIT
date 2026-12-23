# Backend API

The API serves a single local workspace by default. Interactive OpenAPI documentation is available at /docs when the service is running.

## Health and providers

- GET /health returns the service version and status.
- GET /api/v1/providers/status reports configured catalog adapters.

## Imagery

GET /api/v1/imagery/search and GET /api/v1/timeline accept the same parameters.

| Parameter | Meaning |
| --- | --- |
| bbox | West, south, east, north in degrees. West greater than east crosses the antimeridian. |
| start, end | Optional timezone-aware ISO 8601 timestamps. The default range is the previous 180 days. |
| cloud | Maximum cloud percentage from 0 to 100. Default 40. |
| limit | Maximum results from 1 to 100. Default 20. |
| provider | Copernicus or Planet. Default Copernicus. |

Example

~~~text
GET /api/v1/imagery/search?bbox=-58.55,-34.75,-58.30,-34.50&cloud=40&limit=10
~~~

The response contains a selected ranked image, alternatives, retrieval time, and provider. An empty result has a null selected image. Each ranked record contains its score and reasons. A listed preview may still be unavailable at retrieval time.

- GET /api/v1/imagery/{image_id}?provider=Copernicus returns catalog metadata.
- GET /api/v1/imagery/{image_id}?provider=Planet uses the configured Planet adapter.
- GET /api/v1/imagery/{image_id}/preview?provider=Planet returns a supported Planet preview through the backend when available.

An unavailable provider returns 503. Invalid query values return 422. An unknown item or preview returns 404.

## Locations

- GET /api/v1/locations/search?q=Buenos%20Aires&limit=20 searches the bundled geographic index. An optional kind filters city, country, landmark, address, or coordinate records. The bundled index has no address records.
- GET /api/v1/locations/reverse?latitude=-34.6&longitude=-58.4 returns an approximate country from Natural Earth boundaries.
- GET /api/v1/locations/nearby?latitude=-34.6&longitude=-58.4&radius=50000&limit=20 returns indexed places within a radius in meters. PostGIS uses spatial distance queries when configured.

## Saved data

- GET /api/v1/favorites lists favorites.
- POST /api/v1/favorites stores a record with id, kind, label, and a matching place or image payload.
- DELETE /api/v1/favorites/{identifier} removes a favorite.
- GET /api/v1/history lists search history.
- POST /api/v1/history stores a place and its visit time.
- DELETE /api/v1/history clears the local history.

The iPhone app keeps its own local favorites and history. These endpoints support backend clients and do not automatically synchronize with the app.
