from datetime import datetime, timedelta, timezone
import pytest
from pydantic import ValidationError
from app.schemas import Bounds, Imagery
from app.ranking import rank, DEFAULT_WEIGHTS
from app.cache import TTLCache
from app.providers.copernicus import parse_item
from app.providers.planet import PlanetImageryProvider
from app.services.locations import LocationService

NOW = datetime(2026, 1, 10, tzinfo=timezone.utc)
AREA = Bounds(west=-60, south=-35, east=-58, north=-33)

def image(identifier="a", **changes):
    data = dict(id=identifier, provider="Copernicus", acquired=NOW-timedelta(days=5),
                retrieved=NOW, gsd=10, cloud=5, bounds=AREA, preview="https://example.org/preview.jpg",
                attribution="Copernicus")
    return Imagery(**(data | changes))

def test_bounds_and_antimeridian():
    a = Bounds(west=175,south=-10,east=-175,north=10)
    b = Bounds(west=178,south=-5,east=-178,north=5)
    assert len(a.parts()) == 2
    assert a.overlap_fraction(a) == pytest.approx(1)
    assert 0 < a.overlap_fraction(b) < 1
    assert AREA.overlap_fraction(a) == 0
    with pytest.raises(ValidationError):
        Bounds(west=180,south=0,east=-180,north=1)
    with pytest.raises(ValidationError):
        Bounds(west=0,south=5,east=1,north=1)

def test_ranking_is_not_just_recency():
    older = image("clear", acquired=NOW-timedelta(days=10), cloud=0, gsd=10)
    newer = image("cloudy", acquired=NOW-timedelta(days=1), cloud=99, gsd=100)
    result = rank([newer, older], AREA, now=NOW)
    assert result.selected.image.id == "clear"
    assert result.alternatives[0].image.id == "cloudy"
    assert rank([image(preview=None)], AREA, now=NOW).selected is None
    with pytest.raises(ValueError):
        rank([older], AREA, weights=DEFAULT_WEIGHTS | {"cloud": -1}, now=NOW)

def test_stac_dates_and_metadata():
    item = {"id":"test-item", "bbox":[-60,-35,-58,-33],
            "properties":{"datetime":"2026-01-05T12:30:00.123Z",
                          "processing:datetime":"2026-01-06T10:00:00Z",
                          "platform":"sentinel-2a","gsd":10,"eo:cloud_cover":12},
            "assets":{"thumbnail":{"href":"https://example.org/a.jpg"},"B04_10m":{"href":"s3://example"}},
            "geometry":{"type":"Polygon","coordinates":[]}}
    parsed = parse_item(item, NOW)
    assert parsed.acquired.microsecond == 123000
    assert parsed.processed.day == 6 and parsed.bands == ["B04"]
    assert parsed.cloud == 12 and parsed.gsd == 10
    item["properties"]["datetime"] = None
    with pytest.raises(ValueError):
        parse_item(item, NOW)

def test_planet_adapter_metadata_and_query():
    provider = PlanetImageryProvider()
    body = provider.search_body(AREA, NOW-timedelta(days=1), NOW, 25)
    assert body["filter"]["config"][-1]["config"]["lte"] == 0.25
    item = {"id":"test-planet","bbox":[-60,-35,-58,-33],
            "properties":{"acquired":"2026-01-05T12:30:00Z","cloud_cover":0.2,"gsd":3},
            "_links":{"thumbnail":"https://example.org/thumb"}}
    assert provider.parse_item(item).cloud == 20
    del item["bbox"]
    item["geometry"] = {"type":"Polygon","coordinates":[[[179,-1],[-179,-1],[-179,1],[179,1],[179,-1]]]}
    bounds = provider.parse_item(item).bounds
    assert bounds.west == 179 and bounds.east == -179

def test_cache_expiry_and_capacity():
    time = [0]
    cache = TTLCache(5, 2, clock=lambda: time[0])
    cache.put("a", 1)
    cache.put("b", 2)
    assert cache.get("a") == 1
    cache.put("c", 3)
    assert cache.get("b") is None
    time[0] = 5
    assert cache.get("a") is None

def test_locations_accent_coordinates_and_reverse():
    service = LocationService()
    assert any("Argentina" in p.name for p in service.search("argentina"))
    assert service.search("-34.6, -58.4")[0].kind == "coordinate"
    assert service.search("Parque Nacional Iguazu")[0].kind == "landmark"
    assert service.reverse(-34.6, -58.4)["country"] == "Argentina"

