import os
import io
import logging
from datetime import datetime

import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq
import boto3
from sqlalchemy import create_engine

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
log = logging.getLogger(__name__)

PG_DSN         = os.getenv("PG_DSN", "postgresql://admin:admin123@postgres:5432/oilfield")
MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
MINIO_ACCESS   = os.getenv("MINIO_ACCESS_KEY", "minioadmin")
MINIO_SECRET   = os.getenv("MINIO_SECRET_KEY", "minioadmin123")
BUCKET_RAW     = "oilfield-raw"
BUCKET_PROC    = "oilfield-processed"


def get_engine():
    return create_engine(PG_DSN)


def get_s3():
    return boto3.client(
        "s3",
        endpoint_url=MINIO_ENDPOINT,
        aws_access_key_id=MINIO_ACCESS,
        aws_secret_access_key=MINIO_SECRET,
    )


def ensure_bucket(s3, bucket):
    try:
        s3.head_bucket(Bucket=bucket)
    except Exception:
        s3.create_bucket(Bucket=bucket)
        log.info("Bucket '%s' создан", bucket)


def upload_parquet(s3, df, bucket, key):
    table = pa.Table.from_pandas(df)
    buf = io.BytesIO()
    pq.write_table(table, buf, compression="snappy")
    s3.put_object(Bucket=bucket, Key=key, Body=buf.getvalue())
    log.info("Загружено: s3://%s/%s (%d строк)", bucket, key, len(df))


def load_raw_tables(engine, s3):
    for table in ("wells", "pump_failures", "deliveries"):
        df = pd.read_sql(f"SELECT * FROM {table}", engine)
        upload_parquet(s3, df, BUCKET_RAW, f"raw/{table}/{table}.parquet")


def load_production_partitioned(engine, s3):
    df = pd.read_sql("SELECT * FROM production", engine)
    df["production_date"] = pd.to_datetime(df["production_date"])
    df["year"]  = df["production_date"].dt.year
    df["month"] = df["production_date"].dt.month
    for (year, month), chunk in df.groupby(["year", "month"]):
        key = f"raw/production/year={year}/month={month:02d}/data.parquet"
        upload_parquet(s3, chunk.drop(columns=["year", "month"]), BUCKET_RAW, key)


def load_telemetry_partitioned(engine, s3):
    for chunk in pd.read_sql("SELECT * FROM telemetry ORDER BY ts", create_engine(PG_DSN), chunksize=50_000):
        chunk["ts"] = pd.to_datetime(chunk["ts"])
        for date, day_df in chunk.groupby(chunk["ts"].dt.date):
            year, month, day = date.year, date.month, date.day
            key = f"raw/telemetry/year={year}/month={month:02d}/day={day:02d}/data.parquet"
            upload_parquet(s3, day_df, BUCKET_RAW, key)


def load_pump_sensors_partitioned(engine, s3):
    for chunk in pd.read_sql("SELECT * FROM pump_sensors ORDER BY ts", create_engine(PG_DSN), chunksize=50_000):
        chunk["ts"] = pd.to_datetime(chunk["ts"])
        for (pump_id, date), group in chunk.groupby([chunk["pump_id"], chunk["ts"].dt.date]):
            year, month, day = date.year, date.month, date.day
            key = f"raw/pump_sensors/pump_id={pump_id}/year={year}/month={month:02d}/day={day:02d}/data.parquet"
            upload_parquet(s3, group, BUCKET_RAW, key)


def build_processed_marts(engine, s3):
    log.info("Создание аналитических витрин...")

    mart_prod_sql = """
        SELECT
            p.production_date, p.well_id, w.well_name, w.field,
            p.oil_rate, p.water_rate, p.gas_rate,
            AVG(t.pressure)      AS avg_pressure,
            AVG(t.temperature)   AS avg_temperature,
            AVG(t.power_kw)      AS avg_power_kw,
            SUM(t.downtime_hours) AS total_downtime_hours,
            ROUND((SUM(t.downtime_hours) / 24.0 * 100)::numeric, 2) AS downtime_pct
        FROM production p
        JOIN wells w ON w.well_id = p.well_id
        LEFT JOIN telemetry t ON t.well_id = p.well_id AND t.ts::date = p.production_date
        GROUP BY p.production_date, p.well_id, w.well_name, w.field, p.oil_rate, p.water_rate, p.gas_rate
        ORDER BY p.production_date, p.well_id
    """
    df_mart = pd.read_sql(mart_prod_sql, engine)
    df_mart["production_date"] = pd.to_datetime(df_mart["production_date"])
    upload_parquet(s3, df_mart, BUCKET_PROC, "marts/mart_production/data.parquet")

    mart_fail_sql = """
        SELECT
            ps.pump_id, ps.ts, ps.vibration, ps.temperature, ps.current_a, ps.rpm,
            CASE WHEN pf.failure_date IS NOT NULL THEN 1 ELSE 0 END AS is_failure_day,
            EXTRACT(EPOCH FROM (pf.failure_date - ps.ts)) / 3600 AS hours_to_failure
        FROM pump_sensors ps
        LEFT JOIN pump_failures pf
               ON pf.pump_id = ps.pump_id
              AND pf.failure_date >= ps.ts
              AND pf.failure_date < ps.ts + interval '7 days'
        ORDER BY ps.pump_id, ps.ts
    """
    df_fail = pd.read_sql(mart_fail_sql, engine)
    upload_parquet(s3, df_fail, BUCKET_PROC, "marts/mart_failures/data.parquet")

    mart_log_sql = """
        SELECT
            delivery_id, route, delivery_date, volume_tons, cost_rub, delay_hours,
            weather, distance_km, driver_id,
            ROUND((cost_rub / NULLIF(distance_km, 0))::numeric, 2) AS cost_per_km,
            CASE WHEN delay_hours > 0 THEN 1 ELSE 0 END AS is_delayed
        FROM deliveries
        ORDER BY delivery_date
    """
    df_log = pd.read_sql(mart_log_sql, engine)
    df_log["delivery_date"] = pd.to_datetime(df_log["delivery_date"])
    upload_parquet(s3, df_log, BUCKET_PROC, "marts/mart_logistics/data.parquet")


def main():
    log.info("ETL START — %s", datetime.now().isoformat())
    engine = get_engine()
    s3 = get_s3()
    for bucket in (BUCKET_RAW, BUCKET_PROC):
        ensure_bucket(s3, bucket)
    load_raw_tables(engine, s3)
    load_production_partitioned(engine, s3)
    load_telemetry_partitioned(engine, s3)
    load_pump_sensors_partitioned(engine, s3)
    build_processed_marts(engine, s3)
    log.info("ETL DONE")


if __name__ == "__main__":
    main()
