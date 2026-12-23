import httpx
import pytest
from datetime import datetime, timedelta, timezone
from app.providers.planet import PlanetDataTransport, PlanetImageryProvider
from app.schemas import Bounds

@pytest.mark.asyncio
async def test_injected_transport_search_item_and_preview():
    fixture = {"id":"fixture","bbox":[0,0,1,1],
        "properties":{"acquired":"2025-01-01T12:00:00Z","cloud_cover":0.1,"gsd":3},
        "_links":{"thumbnail":"https://example.org/thumbnail"}}
    def respond(request):
        if request.method == "POST":
            assert request.url.path == "/data/v1/quick-search"
            return httpx.Response(200,json={"features":[fixture]})
        if request.url.host == "example.org":
            return httpx.Response(200,content=b"\x89PNG\r\n\x1a\nfixture")
        return httpx.Response(200,json=fixture)
    async with httpx.AsyncClient(transport=httpx.MockTransport(respond)) as client:
        provider = PlanetImageryProvider(PlanetDataTransport(client))
        now = datetime.now(timezone.utc)
        found = await provider.search(Bounds(west=0,south=0,east=1,north=1),
                                      now-timedelta(days=365),now,40,5)
        assert found[0].cloud == 10
        assert (await provider.get("fixture")).id == "fixture"
        assert (await provider.preview("fixture")).startswith(b"\x89PNG")
