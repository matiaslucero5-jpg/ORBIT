from datetime import datetime, timezone, timedelta
import httpx
from app.providers.copernicus import CopernicusImageryProvider, ProviderUnavailable
from app.schemas import Bounds
import pytest

@pytest.mark.asyncio
async def test_catalog_transport_and_failure():
    now = datetime.now(timezone.utc)
    feature = {"id":"fixture","bbox":[0,0,1,1],"properties":{"datetime":"2025-01-01T00:00:00Z",
               "gsd":10,"eo:cloud_cover":4},"assets":{"thumbnail":{"href":"https://example.org/a.jpg"}}}
    async def respond(request):
        assert request.url.params["collections"] == "sentinel-2-l2a"
        return httpx.Response(200,json={"features":[feature]})
    async with httpx.AsyncClient(transport=httpx.MockTransport(respond)) as client:
        result = await CopernicusImageryProvider(client).search(
            Bounds(west=0,south=0,east=1,north=1),now-timedelta(days=1),now,40,5)
        assert result[0].id == "fixture"
    async with httpx.AsyncClient(transport=httpx.MockTransport(lambda request: httpx.Response(503))) as client:
        with pytest.raises(ProviderUnavailable):
            await CopernicusImageryProvider(client).search(
                Bounds(west=0,south=0,east=1,north=1),now-timedelta(days=1),now,40,5)

