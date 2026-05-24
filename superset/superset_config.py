import os

SECRET_KEY = os.getenv("SUPERSET_SECRET_KEY", "supersecretkey1234567890abcdef")

SQLALCHEMY_DATABASE_URI = (
    "postgresql+psycopg2://admin:admin123@postgres:5432/superset_meta"
)

CACHE_CONFIG = {
    "CACHE_TYPE": "SimpleCache",
    "CACHE_DEFAULT_TIMEOUT": 300,
}

FEATURE_FLAGS = {
    "ENABLE_TEMPLATE_PROCESSING": True,
    "DASHBOARD_NATIVE_FILTERS": True,
    "DASHBOARD_CROSS_FILTERS": True,
}

SQL_MAX_ROW = 100_000
DISPLAY_MAX_ROW = 10_000
