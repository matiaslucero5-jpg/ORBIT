import asyncio
from datetime import datetime, timedelta, timezone
import httpx
from app.providers.copernicus import CopernicusImageryProvider
from app.schemas import Bounds

async def main():
    now = datetime.now(timezone.utc)
    async with httpx.AsyncClient(timeout=30, follow_redirects=True) as client:
        provider = CopernicusImageryProvider(client)
        images = await provider.search(Bounds(west=-58.55,south=-34.75,east=-58.30,north=-34.50),
                                       now-timedelta(days=180), now, 40, 5)
        if not images:
            raise SystemExit("No suitable catalog items returned for this period.")
        image = images[0]
        if not image.preview:
            raise SystemExit("Catalog item has no preview.")
        response = await client.get(image.preview)
        response.raise_for_status()
        if not response.content.startswith((b"\xff\xd8\xff", b"\x89PNG\r\n\x1a\n")):
            raise SystemExit("Preview response is not an image.")
        print(f"{image.provider} {image.id} {image.acquired.isoformat()} {image.gsd} m")
        print(f"Preview returned {len(response.content)} bytes.")

if __name__ == "__main__":
    asyncio.run(main())

