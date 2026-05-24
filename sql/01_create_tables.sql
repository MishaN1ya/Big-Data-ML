CREATE TABLE IF NOT EXISTS wells (
    well_id   SERIAL PRIMARY KEY,
    well_name VARCHAR(50)  NOT NULL UNIQUE,
    field     VARCHAR(100) NOT NULL,
    well_type VARCHAR(50)  NOT NULL DEFAULT 'oil',
    depth_m   FLOAT,
    latitude  FLOAT,
    longitude FLOAT,
    commissioned_date DATE,
    status    VARCHAR(20)  NOT NULL DEFAULT 'active'
);

CREATE TABLE IF NOT EXISTS production (
    id              SERIAL PRIMARY KEY,
    well_id         INT    NOT NULL REFERENCES wells(well_id),
    production_date DATE   NOT NULL,
    oil_rate        FLOAT,
    water_rate      FLOAT,
    gas_rate        FLOAT,
    UNIQUE(well_id, production_date)
);

CREATE TABLE IF NOT EXISTS telemetry (
    id             SERIAL PRIMARY KEY,
    well_id        INT       NOT NULL REFERENCES wells(well_id),
    ts             TIMESTAMP NOT NULL,
    pressure       FLOAT,
    temperature    FLOAT,
    power_kw       FLOAT,
    downtime_hours FLOAT
);

CREATE TABLE IF NOT EXISTS well_targets (
    id              SERIAL PRIMARY KEY,
    well_id         INT  NOT NULL REFERENCES wells(well_id),
    target_date     DATE NOT NULL,
    target_oil_rate FLOAT,
    pressure        FLOAT,
    temperature     FLOAT,
    power_kw        FLOAT,
    pump_hours      FLOAT,
    UNIQUE(well_id, target_date)
);

CREATE TABLE IF NOT EXISTS pump_sensors (
    id          SERIAL PRIMARY KEY,
    pump_id     INT       NOT NULL,
    ts          TIMESTAMP NOT NULL,
    vibration   FLOAT,
    temperature FLOAT,
    current_a   FLOAT,
    rpm         FLOAT
);

CREATE TABLE IF NOT EXISTS pump_failures (
    id           SERIAL PRIMARY KEY,
    pump_id      INT       NOT NULL,
    failure_date TIMESTAMP NOT NULL,
    failure_type VARCHAR(100),
    description  TEXT
);

CREATE TABLE IF NOT EXISTS deliveries (
    delivery_id   SERIAL PRIMARY KEY,
    route         VARCHAR(100) NOT NULL,
    delivery_date DATE         NOT NULL,
    volume_tons   FLOAT,
    cost_rub      FLOAT,
    delay_hours   FLOAT DEFAULT 0,
    weather       VARCHAR(50),
    distance_km   FLOAT,
    driver_id     INT
);

CREATE INDEX IF NOT EXISTS idx_production_date    ON production(production_date);
CREATE INDEX IF NOT EXISTS idx_production_well    ON production(well_id);
CREATE INDEX IF NOT EXISTS idx_telemetry_ts       ON telemetry(ts);
CREATE INDEX IF NOT EXISTS idx_telemetry_well     ON telemetry(well_id);
CREATE INDEX IF NOT EXISTS idx_pump_sensors_pump  ON pump_sensors(pump_id);
CREATE INDEX IF NOT EXISTS idx_pump_sensors_ts    ON pump_sensors(ts);
CREATE INDEX IF NOT EXISTS idx_pump_failures_pump ON pump_failures(pump_id);
CREATE INDEX IF NOT EXISTS idx_deliveries_date    ON deliveries(delivery_date);
