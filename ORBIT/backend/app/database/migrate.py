from pathlib import Path
from ..config import Settings
from .repository import PostgresRepository
from ..services.locations import LocationService

def main():
    settings = Settings.from_environment()
    if not settings.database_url:
        raise SystemExit("Set ORBIT_DATABASE_URL to use the database migration.")
    repo = PostgresRepository(settings.database_url)
    folder = Path(__file__).parent / "migrations"
    with repo.connection() as connection:
        connection.execute("""CREATE TABLE IF NOT EXISTS schema_migrations (
            version text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())""")
        for migration in sorted(folder.glob("*.sql")):
            applied = connection.execute("SELECT 1 FROM schema_migrations WHERE version=%s", (migration.name,)).fetchone()
            if not applied:
                connection.execute(migration.read_text(encoding="utf-8"))
                connection.execute("INSERT INTO schema_migrations(version) VALUES (%s)", (migration.name,))
    repo.seed_locations(LocationService().places)
    print("Database migrations applied.")

if __name__ == "__main__":
    main()

