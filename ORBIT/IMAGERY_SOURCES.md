# Imagery and geographic sources

## Copernicus Sentinel-2

The public [Copernicus Data Space STAC API](https://documentation.dataspace.copernicus.eu/APIs/STAC.html) supplies Sentinel-2 Level-2A catalog metadata. ORBIT queries acquisition time, cloud percentage, source GSD, platform, bounding box, visible-band asset names, and the catalog thumbnail. Processing time is shown when provided. Retrieval time records when ORBIT received the metadata.

The visible bands B04, B03, and B02 are reported when the corresponding 10 m assets are listed. The app displays provider thumbnails. Their pixel dimensions may differ from the source GSD. It does not download or render full-resolution spectral assets.

Attribution shown in the app is “Contains modified Copernicus Sentinel data.” See the [Copernicus Data Space terms](https://dataspace.copernicus.eu/terms-and-conditions) for current data and service conditions.

A live check returned a real Sentinel-2 item and JPEG preview during development. Some preview responses use application/octet-stream, which the app handles by decoding the bytes.

## Planet

The [Planet Data API](https://docs.planet.com/develop/apis/data/items/) and [item search documentation](https://docs.planet.com/develop/apis/data/item-search/) describe PSScene metadata, searches, previews, and asset delivery. The backend adapter constructs geographic, date, and cloud filters, parses acquisition metadata, and supports item and thumbnail retrieval through a supplied client.

Planet imagery is commercial. Access, permitted use, delivery, and costs depend on the account and agreement. No commercial account was available for a live test. The default backend reports Planet as unavailable. Full-resolution asset ordering and delivery are not implemented.

## Mapbox

The optional [Mapbox Maps SDK](https://docs.mapbox.com/ios/maps/) provides standard and satellite basemaps. Mapbox usage and costs depend on its current terms and pricing. The satellite basemap is a mosaic. ORBIT does not receive per-capture dates or GSD for that mosaic, so the interface identifies those values as unavailable.

## Geographic data

The offline globe, country boundaries, and initial city index derive from [Natural Earth](https://www.naturalearthdata.com/about/terms-of-use/), using its 1:110m country and populated-place data. The data is public domain. The source revision is ca96624a56bd078437bca8184e78163e5039ad19 in the [Natural Earth repository](https://github.com/nvkelso/natural-earth-vector/tree/ca96624a56bd078437bca8184e78163e5039ad19).

The three featured natural landmarks use coordinates from UNESCO World Heritage maps for [Iguazú](https://whc.unesco.org/en/list/303/maps/), [Los Glaciares](https://whc.unesco.org/en/list/145/maps/), and [Grand Canyon](https://whc.unesco.org/en/list/75/maps/). Boundary representations are approximate and should not be used for surveying.

Apple MapKit supplies additional place and address results when available. Its results and service availability are governed by Apple terms.

## Comparison limits

Catalog previews may cover different areas, use different resolutions, or have different framing. ORBIT warns when bounding boxes, provider, or source GSD differ. The slider is a visual comparison of previews. It does not perform spatial registration or support quantitative pixel comparisons.
