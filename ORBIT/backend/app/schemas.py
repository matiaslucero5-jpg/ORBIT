from datetime import datetime, timezone
from typing import Any, Literal
from pydantic import AwareDatetime, BaseModel, Field, model_validator

class Bounds(BaseModel):
    west: float = Field(ge=-180, le=180)
    south: float = Field(ge=-90, le=90)
    east: float = Field(ge=-180, le=180)
    north: float = Field(ge=-90, le=90)

    @model_validator(mode="after")
    def valid(self):
        if self.south >= self.north or self.west == self.east or (self.west == 180 and self.east == -180):
            raise ValueError("Bounds must have positive area")
        return self

    def parts(self):
        if self.west < self.east:
            return [self]
        result = []
        if self.west < 180:
            result.append(Bounds(west=self.west, south=self.south, east=180, north=self.north))
        if self.east > -180:
            result.append(Bounds(west=-180, south=self.south, east=self.east, north=self.north))
        if not result:
            raise ValueError("Bounds must have positive area")
        return result

    def area(self):
        import math
        return sum((p.east-p.west) * math.pi / 180 *
                   (math.sin(math.radians(p.north))-math.sin(math.radians(p.south)))
                   for p in self.parts())

    def overlap_fraction(self, other):
        total = 0.0
        for a in self.parts():
            for b in other.parts():
                w, s, e, n = max(a.west,b.west), max(a.south,b.south), min(a.east,b.east), min(a.north,b.north)
                if w < e and s < n:
                    total += Bounds(west=w,south=s,east=e,north=n).area()
        return min(1.0, total / self.area())

class Place(BaseModel):
    id: str = Field(max_length=200)
    name: str = Field(min_length=1, max_length=250)
    nameEs: str | None = None
    region: str = ""
    kind: Literal["city", "country", "landmark", "address", "coordinate"]
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)

class Imagery(BaseModel):
    id: str
    provider: Literal["Copernicus", "Planet"]
    acquired: AwareDatetime
    processed: AwareDatetime | None = None
    retrieved: AwareDatetime
    sensor: str | None = None
    gsd: float | None = Field(default=None, gt=0)
    cloud: float | None = Field(default=None, ge=0, le=100)
    bounds: Bounds
    footprint: dict[str, Any] | None = None
    bands: list[str] = []
    preview: str | None = None
    attribution: str
    source: str | None = None

class RankedImage(BaseModel):
    image: Imagery
    score: float
    reasons: list[str]

class SearchResult(BaseModel):
    selected: RankedImage | None
    alternatives: list[RankedImage]
    retrieved: datetime
    provider: str

class Favorite(BaseModel):
    id: str = Field(min_length=1, max_length=200)
    kind: Literal["place", "image"]
    label: str = Field(min_length=1, max_length=250)
    place: Place | None = None
    image: Imagery | None = None
    created: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

class HistoryEntry(BaseModel):
    place: Place
    visited: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

