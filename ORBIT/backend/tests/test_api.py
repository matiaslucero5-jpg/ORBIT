from datetime import datetime, timezone
from fastapi.testclient import TestClient
from app.config import Settings
from app.main import create_app
from app.schemas import Bounds, Imagery
from app.providers.planet import PlanetImageryProvider
from app.database.repository import LocalRepository

class FakeCopernicus:
    def __init__(self):
        self.calls = 0

    async def search(self, bounds, start, end, cloud, limit):
        self.calls += 1
        return [Imagery(id="fixture",provider="Copernicus",acquired=start,
                        retrieved=datetime.now(timezone.utc),bounds=bounds,gsd=10,cloud=5,
                        preview="https://example.org/test.jpg",attribution="Test fixture")]

    async def get(self, image_id):
        return None

def test_search_validation_cache_and_provider_status(tmp_path):
    provider = FakeCopernicus()
    settings = Settings(state_file=tmp_path / "state.json")
    with TestClient(create_app(settings, {"Copernicus":provider,"Planet":PlanetImageryProvider()})) as client:
        assert client.get("/health").json()["version"] == "1.0.0"
        assert client.get("/api/v1/providers/status").json()["Planet"]["configured"] is False
        args = dict(bbox="-60,-35,-58,-33",start="2025-01-01T00:00:00Z",end="2025-02-01T00:00:00Z")
        response = client.get("/api/v1/imagery/search",params=args)
        assert response.status_code == 200
        assert response.json()["selected"]["image"]["id"] == "fixture"
        assert client.get("/api/v1/timeline",params=args).status_code == 200
        assert provider.calls == 1
        assert client.get("/api/v1/imagery/search",params=args | {"bbox":"0,0,0,1"}).status_code == 422
        assert client.get("/api/v1/imagery/search",params=args | {"start":"2025-03-01T00:00:00Z"}).status_code == 422
        assert client.get("/api/v1/imagery/search",params=args | {"provider":"Planet"}).status_code == 503
        assert client.get("/api/v1/imagery/missing").status_code == 404

def test_favorites_persist_and_history(tmp_path):
    settings = Settings(state_file=tmp_path / "state.json")
    place = dict(id="ba",name="Buenos Aires",region="Argentina",kind="city",latitude=-34.6,longitude=-58.4)
    with TestClient(create_app(settings, {})) as client:
        assert client.post("/api/v1/favorites",json=dict(id="place:ba",kind="place",label="Buenos Aires",place=place)).status_code == 200
        assert client.post("/api/v1/history",json={"place":place}).status_code == 200
        assert client.post("/api/v1/favorites",json=dict(id="bad",kind="image",label="Bad")).status_code == 422
    with TestClient(create_app(settings, {})) as client:
        assert len(client.get("/api/v1/favorites").json()) == 1
        assert len(client.get("/api/v1/history").json()) == 1
        assert client.delete("/api/v1/favorites/place:ba").status_code == 200
        assert client.delete("/api/v1/history").status_code == 200

def test_location_routes(tmp_path):
    with TestClient(create_app(Settings(state_file=tmp_path / "state.json"), {})) as client:
        assert client.get("/api/v1/locations/search",params={"q":"Buenos Aires"}).json()
        assert client.get("/api/v1/locations/reverse",params={"latitude":91,"longitude":0}).status_code == 422
        nearby = client.get("/api/v1/locations/nearby",params={"latitude":-34.61,"longitude":-58.43,"radius":5000})
        assert nearby.status_code == 200
        assert any(p["name"] == "Buenos Aires" for p in nearby.json())

