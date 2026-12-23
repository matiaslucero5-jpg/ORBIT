from datetime import datetime, timezone
from typing import Awaitable, Callable
from urllib.parse import quote
import httpx
from ..schemas import Bounds, Imagery
from .copernicus import ProviderUnavailable

class PlanetDataTransport:
    """Data API operations using a caller-supplied backend HTTP client."""
    def __init__(self, client: httpx.AsyncClient):
        self.client = client

    async def __call__(self, body: dict, limit: int):
        try:
            response = await self.client.post("https://api.planet.com/data/v1/quick-search",
                                              params={"_page_size":str(limit)}, json=body)
            response.raise_for_status()
            return response.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise ProviderUnavailable("Planet catalog is unavailable") from exc

    async def item(self, image_id: str):
        try:
            response = await self.client.get("https://api.planet.com/data/v1/item-types/PSScene/items/" +
                                             quote(image_id, safe=""))
            if response.status_code == 404:
                return None
            response.raise_for_status()
            return response.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise ProviderUnavailable("Planet item is unavailable") from exc

    async def preview(self, image_id: str):
        item = await self.item(image_id)
        if item is None:
            return None
        url = item.get("_links", {}).get("thumbnail")
        if not url or not url.startswith("https://"):
            return None
        try:
            response = await self.client.get(url)
            response.raise_for_status()
            return response.content
        except httpx.HTTPError as exc:
            raise ProviderUnavailable("Planet preview is unavailable") from exc

class PlanetImageryProvider:
    name = "Planet"

    def __init__(self, search_transport: Callable[..., Awaitable[dict]] | None = None):
        self.search_transport = search_transport

    def search_body(self, bounds: Bounds, start: datetime, end: datetime, cloud: float):
        if bounds.west > bounds.east:
            raise ValueError("Split antimeridian bounds before building a Planet query")
        w,s,e,n = bounds.west,bounds.south,bounds.east,bounds.north
        polygon = {"type":"Polygon","coordinates":[[[w,s],[e,s],[e,n],[w,n],[w,s]]]}
        return {"item_types":["PSScene"], "filter":{"type":"AndFilter","config":[
            {"type":"GeometryFilter","field_name":"geometry","config":polygon},
            {"type":"DateRangeFilter","field_name":"acquired","config":{"gte":start.isoformat(),"lte":end.isoformat()}},
            {"type":"RangeFilter","field_name":"cloud_cover","config":{"lte":cloud/100}}]}}

    def parse_item(self, feature: dict) -> Imagery:
        p = feature["properties"]
        b = feature.get("bbox")
        if b:
            if len(b) == 6:
                b = [b[0], b[1], b[3], b[4]]
            bounds = Bounds(west=b[0],south=b[1],east=b[2],north=b[3])
        else:
            def points(value):
                if len(value) >= 2 and isinstance(value[0], (int, float)):
                    yield value[:2]
                else:
                    for child in value:
                        yield from points(child)
            coordinates = list(points(feature["geometry"]["coordinates"]))
            longitudes = sorted({point[0] for point in coordinates})
            gaps = [(longitudes[(i+1) % len(longitudes)] + (360 if i == len(longitudes)-1 else 0)
                     - lon, i) for i, lon in enumerate(longitudes)]
            _, i = max(gaps)
            bounds = Bounds(west=longitudes[(i+1) % len(longitudes)], east=longitudes[i],
                            south=min(p[1] for p in coordinates), north=max(p[1] for p in coordinates))
        acquired = datetime.fromisoformat(p["acquired"].replace("Z","+00:00"))
        cloud = p.get("cloud_cover")
        return Imagery(id=feature["id"], provider="Planet", acquired=acquired,
            retrieved=datetime.now(timezone.utc), sensor=p.get("instrument") or p.get("satellite_id"),
            gsd=p.get("gsd"), cloud=cloud*100 if cloud is not None else None,
            bounds=bounds,
            footprint=feature.get("geometry"), preview=feature.get("_links",{}).get("thumbnail"),
            attribution="Planet imagery", source=feature.get("_links",{}).get("_self"))

    async def search(self, bounds: Bounds, start: datetime, end: datetime, cloud: float, limit: int):
        if self.search_transport is None:
            raise ProviderUnavailable("Planet transport is not configured")
        images = []
        for box in bounds.parts():
            response = await self.search_transport(self.search_body(box, start, end, cloud), limit)
            for feature in response.get("features", []):
                try:
                    images.append(self.parse_item(feature))
                except (KeyError, TypeError, ValueError, IndexError):
                    continue
        return images[:limit]

    async def get(self, image_id: str):
        if not hasattr(self.search_transport, "item"):
            raise ProviderUnavailable("Planet transport is not configured")
        item = await self.search_transport.item(image_id)
        return self.parse_item(item) if item else None

    async def preview(self, image_id: str):
        if not hasattr(self.search_transport, "preview"):
            raise ProviderUnavailable("Planet transport is not configured")
        return await self.search_transport.preview(image_id)

