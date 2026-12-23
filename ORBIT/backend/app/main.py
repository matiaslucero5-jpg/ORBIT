from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
from typing import Annotated, Literal
import httpx
from fastapi import FastAPI, HTTPException, Query, Response
from pydantic import AwareDatetime, ValidationError
from starlette.concurrency import run_in_threadpool
from .cache import TTLCache
from .config import Settings
from .database.repository import LocalRepository, PostgresRepository
from .providers.copernicus import CopernicusImageryProvider, ProviderUnavailable
from .providers.planet import PlanetDataTransport, PlanetImageryProvider
from .ranking import rank
from .schemas import Bounds, Favorite, HistoryEntry, Place
from .services.locations import LocationService

def parse_bounds(value: str) -> Bounds:
    try:
        w, s, e, n = map(float, value.split(","))
        return Bounds(west=w, south=s, east=e, north=n)
    except (ValueError, ValidationError) as exc:
        raise HTTPException(422, "bbox must be west,south,east,north with positive area") from exc

def create_app(settings=None, providers=None, repository=None, planet_client=None):
    settings = settings or Settings.from_environment()
    repository = repository or (PostgresRepository(settings.database_url) if settings.database_url
                                else LocalRepository(settings.state_file))
    locations = LocationService()
    cache = TTLCache(settings.cache_seconds)

    @asynccontextmanager
    async def lifespan(app):
        async with httpx.AsyncClient(timeout=25, follow_redirects=True) as client:
            app.state.providers = providers if providers is not None else {
                "Copernicus": CopernicusImageryProvider(client),
                "Planet": PlanetImageryProvider(PlanetDataTransport(planet_client) if planet_client else None)}
            yield

    app = FastAPI(title="ORBIT", version="1.0.0", lifespan=lifespan)

    @app.get("/health")
    def health():
        return {"status": "ok", "version": "1.0.0"}

    @app.get("/api/v1/providers/status")
    def status():
        planet = app.state.providers.get("Planet")
        return {"Copernicus": {"configured": "Copernicus" in app.state.providers, "catalog": "public STAC"},
                "Planet": {"configured": bool(planet and getattr(planet, "search_transport", None)),
                           "catalog": "transport required"}}

    @app.get("/api/v1/imagery/search")
    @app.get("/api/v1/timeline")
    async def imagery_search(
        bbox: str,
        start: AwareDatetime | None = None,
        end: AwareDatetime | None = None,
        cloud: Annotated[float, Query(ge=0, le=100)] = 40,
        limit: Annotated[int, Query(ge=1, le=100)] = 20,
        provider: Literal["Copernicus", "Planet"] = "Copernicus"
    ):
        area = parse_bounds(bbox)
        today = datetime.now(timezone.utc).replace(second=0, microsecond=0)
        end = end or today
        start = start or end - timedelta(days=180)
        if start >= end:
            raise HTTPException(422, "start must precede end")
        key = (bbox, start, end, cloud, limit, provider)
        cached = cache.get(key)
        if cached is not None:
            return cached
        adapter = app.state.providers.get(provider)
        if adapter is None:
            raise HTTPException(503, "Provider is not configured")
        try:
            images = await adapter.search(area, start, end, cloud, limit)
        except ProviderUnavailable as exc:
            raise HTTPException(503, str(exc)) from exc
        await run_in_threadpool(repository.store_images, images)
        result = rank(images, area)
        result.provider = provider
        cache.put(key, result)
        return result

    @app.get("/api/v1/imagery/{image_id}")
    async def imagery_detail(image_id: str, provider: Literal["Copernicus", "Planet"] = "Copernicus"):
        adapter = app.state.providers.get(provider)
        if not adapter or not hasattr(adapter, "get"):
            raise HTTPException(503, "Provider is unavailable")
        try:
            result = await adapter.get(image_id)
        except ProviderUnavailable as exc:
            raise HTTPException(503, str(exc)) from exc
        if result is None:
            raise HTTPException(404, "Image not found")
        return result

    @app.get("/api/v1/imagery/{image_id}/preview")
    async def imagery_preview(image_id: str, provider: Literal["Planet"] = "Planet"):
        adapter = app.state.providers.get(provider)
        if not adapter or not hasattr(adapter, "preview"):
            raise HTTPException(503, "Provider is unavailable")
        try:
            data = await adapter.preview(image_id)
        except ProviderUnavailable as exc:
            raise HTTPException(503, str(exc)) from exc
        if not data:
            raise HTTPException(404, "Preview not found")
        if data.startswith(b"\xff\xd8\xff"):
            return Response(data, media_type="image/jpeg")
        if data.startswith(b"\x89PNG\r\n\x1a\n"):
            return Response(data, media_type="image/png")
        raise HTTPException(502, "Unsupported preview format")

    @app.get("/api/v1/locations/search")
    def location_search(q: Annotated[str, Query(min_length=1, max_length=200)],
                        limit: Annotated[int, Query(ge=1, le=50)] = 20,
                        kind: Literal["city", "country", "landmark", "address", "coordinate"] | None = None):
        return locations.search(q, limit, kind)

    @app.get("/api/v1/locations/reverse")
    def reverse(latitude: Annotated[float, Query(ge=-90, le=90)],
                longitude: Annotated[float, Query(ge=-180, le=180)]):
        return locations.reverse(latitude, longitude)

    @app.get("/api/v1/locations/nearby")
    def nearby(latitude: Annotated[float, Query(ge=-90, le=90)],
               longitude: Annotated[float, Query(ge=-180, le=180)],
               radius: Annotated[float, Query(gt=0, le=1000000)] = 50000,
               limit: Annotated[int, Query(ge=1, le=50)] = 20):
        if isinstance(repository, PostgresRepository):
            return repository.nearby(latitude, longitude, radius, limit)
        return locations.nearby(latitude, longitude, radius, limit)

    @app.get("/api/v1/favorites")
    def favorites():
        return repository.favorites()

    @app.post("/api/v1/favorites")
    def save_favorite(favorite: Favorite):
        if (favorite.kind == "place" and not favorite.place) or (favorite.kind == "image" and not favorite.image):
            raise HTTPException(422, "Favorite payload does not match kind")
        return repository.save_favorite(favorite)

    @app.delete("/api/v1/favorites/{identifier}")
    def delete_favorite(identifier: str):
        if not repository.delete_favorite(identifier):
            raise HTTPException(404, "Favorite not found")
        return {"removed": True}

    @app.get("/api/v1/history")
    def history():
        return repository.history()

    @app.post("/api/v1/history")
    def add_history(entry: HistoryEntry):
        return repository.add_history(entry)

    @app.delete("/api/v1/history")
    def clear_history():
        repository.clear_history()
        return {"removed": True}

    return app

app = create_app()

