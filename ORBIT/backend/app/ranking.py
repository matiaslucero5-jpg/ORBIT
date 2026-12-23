from datetime import datetime, timezone
from .schemas import Bounds, Imagery, RankedImage, SearchResult

DEFAULT_WEIGHTS = {"recency": 0.30, "cloud": 0.25, "resolution": 0.20, "coverage": 0.15,
                   "availability": 0.05, "reliability": 0.05}
PROVIDER_RELIABILITY = {"Copernicus": 1.0, "Planet": 0.5}

def rank(images: list[Imagery], area: Bounds, weights=None, now=None) -> SearchResult:
    now = now or datetime.now(timezone.utc)
    weights = weights or DEFAULT_WEIGHTS
    if set(weights) != set(DEFAULT_WEIGHTS) or any(v < 0 for v in weights.values()) or sum(weights.values()) <= 0:
        raise ValueError("Invalid ranking weights")
    ranked = []
    for image in images:
        age = (now - image.acquired).total_seconds() / 86400
        coverage = area.overlap_fraction(image.bounds)
        if age < 0 or coverage <= 0 or not image.preview:
            continue
        values = {"recency": 1 / (1 + age / 30),
                  "cloud": 1 - image.cloud / 100 if image.cloud is not None else 0,
                  "resolution": 10 / (10 + image.gsd) if image.gsd else 0,
                  "coverage": coverage, "availability": 1,
                  "reliability": PROVIDER_RELIABILITY.get(image.provider, 0.5)}
        score = sum(values[k] * weights[k] for k in values) / sum(weights.values())
        reasons = [f"Age: {age:.1f} days", f"Bounding-box overlap: {coverage:.0%}",
                   f"Cloud: {image.cloud:.1f}%" if image.cloud is not None else "Cloud cover unavailable",
                   f"Source GSD: {image.gsd:g} m" if image.gsd else "Source GSD unavailable",
                   "Preview listed by provider", "Provider reliability uses a configurable heuristic"]
        ranked.append(RankedImage(image=image, score=round(score, 4), reasons=reasons))
    ranked.sort(key=lambda r: (r.score, r.image.acquired), reverse=True)
    return SearchResult(selected=ranked[0] if ranked else None, alternatives=ranked[1:],
                        retrieved=now, provider=images[0].provider if images else "Copernicus")

