# Privacy

ORBIT requests foreground location only when the user selects My location. The current coordinate centers the globe and is not automatically added to search history. A user can explicitly save the location.

Saved places, image references, language, and recent searches are stored locally on the iPhone. The Saved screen lets users remove items and clear search history. Removing the app normally removes its local application data.

MapKit receives search terms when online place search is used. Copernicus receives the requested geographic bounds and time filters during catalog searches. Preview requests go to the image provider. When Mapbox is used, its SDK requests map content. Each service has its own terms and privacy practices.

If a backend is configured for Planet, it receives the search area and filters and serves supported preview requests. The backend can retain metadata, favorites, and search history in its local file or PostGIS database. Server operators may also retain request logs according to their deployment practices.

The application code includes no advertising or analytics SDK. Map and service providers may collect data under their own policies. The included backend is designed for a single local workspace and needs further deployment work before use by multiple users.
