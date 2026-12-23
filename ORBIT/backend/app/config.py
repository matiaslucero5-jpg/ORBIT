from dataclasses import dataclass
from pathlib import Path
import os

ROOT = Path(__file__).resolve().parents[1]

@dataclass(frozen=True)
class Settings:
    database_url: str | None = None
    state_file: Path = ROOT / "state" / "orbit.json"
    cache_seconds: int = 300

    @classmethod
    def from_environment(cls):
        return cls(database_url=os.environ.get("ORBIT_DATABASE_URL"),
                   state_file=Path(os.environ.get("ORBIT_STATE_FILE", str(ROOT / "state" / "orbit.json"))))

