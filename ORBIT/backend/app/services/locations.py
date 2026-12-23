import json
import math
import unicodedata
from pathlib import Path
from ..schemas import Place

DATA = Path(__file__).resolve().parents[2] / "data"

def normalize(value: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFKD", value.casefold())
                   if not unicodedata.combining(c)).strip()

def inside_ring(lon, lat, ring):
    inside = False
    for a, b in zip(ring, ring[1:] + ring[:1]):
        x1, y1 = a[:2]
        x2, y2 = b[:2]
        if (y1 > lat) != (y2 > lat) and lon < (x2-x1)*(lat-y1)/(y2-y1)+x1:
            inside = not inside
    return inside

def inside_polygon(lon, lat, rings):
    return bool(rings) and inside_ring(lon, lat, rings[0]) and not any(
        inside_ring(lon, lat, hole) for hole in rings[1:])

class LocationService:
    def __init__(self, data=DATA):
        self.places = [Place.model_validate(p) for p in json.loads((data / "places.json").read_text(encoding="utf-8"))]
        self.countries = json.loads((data / "countries.geojson").read_text(encoding="utf-8"))["features"]

    def search(self, query: str, limit: int = 20, kind: str | None = None):
        q = normalize(query)
        if not q:
            return []
        try:
            lat, lon = (float(n.strip()) for n in query.split(","))
            if -90 <= lat <= 90 and -180 <= lon <= 180 and kind in (None, "coordinate"):
                return [Place(id=f"coord:{lat:.6f},{lon:.6f}", name=f"{lat:.4f}, {lon:.4f}",
                              kind="coordinate", latitude=lat, longitude=lon)]
        except (ValueError, TypeError):
            pass
        found = []
        for place in self.places:
            if kind and place.kind != kind:
                continue
            names = [normalize(place.name), normalize(place.nameEs or "")]
            if any(q in name for name in names) or q in normalize(place.region):
                found.append((0 if any(n.startswith(q) for n in names) else 1, place))
        return [p for _, p in sorted(found, key=lambda x: (x[0], x[1].name))[:limit]]

    def reverse(self, lat: float, lon: float):
        for feature in self.countries:
            geometry = feature["geometry"]
            polygons = [geometry["coordinates"]] if geometry["type"] == "Polygon" else geometry["coordinates"]
            if any(inside_polygon(lon, lat, polygon) for polygon in polygons):
                name = feature["properties"].get("ADMIN", "")
                return {"latitude": lat, "longitude": lon, "country": name,
                        "accuracy": "Natural Earth 1:110m boundary approximation"}
        return {"latitude": lat, "longitude": lon, "country": None,
                "accuracy": "Natural Earth 1:110m boundary approximation"}

    def nearby(self, lat, lon, radius, limit):
        def distance(p):
            a, b = math.radians(lat), math.radians(p.latitude)
            dlat, dlon = b-a, math.radians(p.longitude-lon)
            h = math.sin(dlat/2)**2 + math.cos(a)*math.cos(b)*math.sin(dlon/2)**2
            return 6371008.8 * 2 * math.asin(min(1, math.sqrt(h)))
        measured = sorted(((distance(p), p) for p in self.places), key=lambda x: x[0])
        return [p for d, p in measured if d <= radius][:limit]

