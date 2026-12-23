import asyncio
from datetime import datetime, timezone
from urllib.parse import quote
import httpx
from ..schemas import Bounds, Imagery

BASE = "https://stac.dataspace.copernicus.eu/v1"

class ProviderUnavailable(Exception):
    pass

def parse_item(item: dict, retrieved: datetime | None = None) -> Imagery:
    p = item["properties"]
    bbox = item["bbox"]
    if len(bbox) == 6:
        bbox = [bbox[0], bbox[1], bbox[3], bbox[4]]
    assets = item.get("assets", {})
    thumb = assets.get("thumbnail", {}).get("href")
    if not thumb or not thumb.startswith("https://"):
        thumb = None
    def date(value):
        return datetime.fromisoformat(value.replace("Z", "+00:00")) if value else None
    acquired = date(p.get("datetime"))
    if not acquired or acquired.tzinfo is None:
        raise ValueError("Missing acquisition time")
    bands = [b for b in ("B04", "B03", "B02") if b + "_10m" in assets]
    return Imagery(id=item["id"], provider="Copernicus", acquired=acquired,
        processed=date(p.get("processing:datetime")), retrieved=retrieved or datetime.now(timezone.utc),
        sensor=p.get("platform"), gsd=p.get("gsd"), cloud=p.get("eo:cloud_cover"),
        bounds=Bounds(west=bbox[0],south=bbox[1],east=bbox[2],north=bbox[3]),
        footprint=item.get("geometry"), bands=bands, preview=thumb,
        attribution="Contains modified Copernicus Sentinel data",
        source=BASE + "/collections/sentinel-2-l2a/items/" + quote(item["id"], safe=""))

class CopernicusImageryProvider:
    name = "Copernicus"
    def __init__(self, client: httpx.AsyncClient):
        self.client = client

    async def search(self, bounds: Bounds, start: datetime, end: datetime, cloud: float, limit: int):
        async def part(box):
            params = {"collections": "sentinel-2-l2a", "bbox": f"{box.west},{box.south},{box.east},{box.north}",
                      "datetime": start.isoformat().replace("+00:00","Z") + "/" + end.isoformat().replace("+00:00","Z"),
                      "filter": f"eo:cloud_cover <= {cloud}", "limit": str(limit),
                      "sortby": "-properties.datetime"}
            try:
                response = await self.client.get(BASE + "/search", params=params)
                response.raise_for_status()
                features = response.json()["features"]
            except (httpx.HTTPError, KeyError, ValueError) as exc:
                raise ProviderUnavailable("Copernicus catalog is unavailable") from exc
            result = []
            for feature in features:
                try:
                    result.append(parse_item(feature))
                except (KeyError, TypeError, ValueError):
                    continue
            return result
        groups = await asyncio.gather(*(part(box) for box in bounds.parts()))
        return list({image.id: image for group in groups for image in group}.values())[:limit]

    async def get(self, image_id: str):
        try:
            response = await self.client.get(BASE + "/collections/sentinel-2-l2a/items/" + quote(image_id, safe=""))
            if response.status_code == 404:
                return None
            response.raise_for_status()
            return parse_item(response.json())
        except (httpx.HTTPError, KeyError, TypeError, ValueError) as exc:
            raise ProviderUnavailable("Copernicus item is unavailable") from exc

