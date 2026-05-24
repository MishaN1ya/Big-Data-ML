INSERT INTO wells (well_name, field, well_type, depth_m, latitude, longitude, commissioned_date, status) VALUES
('W-001', 'Северное', 'oil', 2450, 61.52, 72.31, '2018-03-15', 'active'),
('W-002', 'Северное', 'oil', 2610, 61.55, 72.36, '2018-06-20', 'active'),
('W-003', 'Северное', 'oil', 2380, 61.49, 72.28, '2019-01-10', 'active'),
('W-004', 'Северное', 'oil', 2720, 61.58, 72.40, '2019-05-25', 'active'),
('W-005', 'Северное', 'oil', 2500, 61.53, 72.33, '2020-02-14', 'active'),
('W-006', 'Южное',    'oil', 3100, 59.42, 70.15, '2017-08-01', 'active'),
('W-007', 'Южное',    'oil', 2950, 59.45, 70.18, '2017-11-30', 'active'),
('W-008', 'Южное',    'oil', 3200, 59.39, 70.12, '2018-09-17', 'active'),
('W-009', 'Южное',    'oil', 3050, 59.47, 70.21, '2019-12-05', 'active'),
('W-010', 'Южное',    'oil', 2850, 59.44, 70.16, '2021-03-22', 'active')
ON CONFLICT DO NOTHING;

INSERT INTO production (well_id, production_date, oil_rate, water_rate, gas_rate)
SELECT
    w.well_id,
    d.dt::date,
    GREATEST(0, base_rate
        + 15 * SIN(EXTRACT(DOY FROM d.dt) * 2 * PI() / 365)
        + (RANDOM() - 0.5) * 20
        - 0.04 * EXTRACT(DOY FROM d.dt)
        + CASE WHEN RANDOM() < 0.05 THEN -40 ELSE 0 END
    ),
    GREATEST(0, (base_rate * 0.45) + (RANDOM() - 0.5) * 10),
    GREATEST(0, (base_rate * 8)    + (RANDOM() - 0.5) * 200)
FROM (
    VALUES
        (1,  90.0), (2, 110.0), (3,  75.0), (4, 130.0), (5,  95.0),
        (6, 155.0), (7, 145.0), (8, 170.0), (9, 120.0), (10, 80.0)
) w(well_id, base_rate)
CROSS JOIN (
    SELECT generate_series('2024-01-01'::timestamp, '2024-12-31'::timestamp, '1 day'::interval) AS dt
) d
ON CONFLICT DO NOTHING;

INSERT INTO telemetry (well_id, ts, pressure, temperature, power_kw, downtime_hours)
SELECT
    w.well_id,
    t.ts,
    GREATEST(50, base_p + (RANDOM() - 0.5) * 20 + 5 * SIN(EXTRACT(HOUR FROM t.ts) * PI() / 12)),
    GREATEST(20, base_t + (RANDOM() - 0.5) * 5  + 3 * SIN(EXTRACT(DOY FROM t.ts) * 2 * PI() / 365)),
    GREATEST(10, base_pw + (RANDOM() - 0.5) * 15),
    CASE WHEN RANDOM() < 0.03 THEN ROUND((1 + RANDOM() * 5)::numeric, 1) ELSE 0 END
FROM (
    VALUES
        (1, 180.0, 65.0, 75.0), (2, 195.0, 68.0, 82.0), (3, 165.0, 62.0, 68.0),
        (4, 210.0, 72.0, 95.0), (5, 185.0, 66.0, 78.0), (6, 230.0, 78.0, 110.0),
        (7, 220.0, 75.0, 105.0),(8, 245.0, 80.0, 120.0),(9, 205.0, 70.0, 92.0),
        (10,175.0, 63.0, 72.0)
) w(well_id, base_p, base_t, base_pw)
CROSS JOIN (
    SELECT generate_series('2024-01-01'::timestamp, '2024-12-31 18:00'::timestamp, '6 hours'::interval) AS ts
) t;

INSERT INTO well_targets (well_id, target_date, target_oil_rate, pressure, temperature, power_kw, pump_hours)
SELECT
    p.well_id, p.production_date, p.oil_rate,
    AVG(t.pressure), AVG(t.temperature), AVG(t.power_kw),
    24.0 - SUM(t.downtime_hours)
FROM production p
JOIN telemetry t ON t.well_id = p.well_id AND t.ts::date = p.production_date
GROUP BY p.well_id, p.production_date, p.oil_rate
ON CONFLICT DO NOTHING;

INSERT INTO pump_sensors (pump_id, ts, vibration, temperature, current_a, rpm)
SELECT
    pump_id, ts,
    GREATEST(0.1,
        base_vib + (RANDOM() - 0.5) * 0.3
        + CASE
            WHEN days_to_failure BETWEEN 0 AND 7  THEN (7.0 - days_to_failure) * 0.8
            WHEN days_to_failure BETWEEN 7 AND 14 THEN (14.0 - days_to_failure) * 0.2
            ELSE 0
          END
    ),
    GREATEST(30,
        base_temp + (RANDOM() - 0.5) * 3
        + CASE WHEN days_to_failure BETWEEN 0 AND 5 THEN (5.0 - days_to_failure) * 4 ELSE 0 END
    ),
    GREATEST(5,  base_curr + (RANDOM() - 0.5) * 2),
    GREATEST(100, base_rpm + (RANDOM() - 0.5) * 50)
FROM (
    SELECT
        p.pump_id, t.ts, p.base_vib, p.base_temp, p.base_curr, p.base_rpm,
        EXTRACT(EPOCH FROM (f.failure_ts - t.ts)) / 86400.0 AS days_to_failure
    FROM (VALUES
        (1, 1.2, 65.0, 28.0, 1450.0), (2, 0.9, 60.0, 25.0, 1480.0),
        (3, 1.5, 70.0, 30.0, 1420.0), (4, 1.1, 63.0, 27.0, 1460.0),
        (5, 1.3, 67.0, 29.0, 1440.0)
    ) p(pump_id, base_vib, base_temp, base_curr, base_rpm)
    CROSS JOIN (
        SELECT generate_series('2024-01-01'::timestamp, '2024-06-30 23:00'::timestamp, '1 hour'::interval) AS ts
    ) t
    LEFT JOIN (VALUES
        (1, '2024-03-15 14:00'::timestamp), (2, '2024-05-02 09:00'::timestamp),
        (3, '2024-02-20 06:00'::timestamp), (4, '2024-06-10 18:00'::timestamp),
        (5, '2024-04-25 11:00'::timestamp)
    ) f(pump_id, failure_ts) ON f.pump_id = p.pump_id
) sub;

INSERT INTO pump_failures (pump_id, failure_date, failure_type, description) VALUES
(1, '2024-03-15 14:00', 'подшипник',  'Разрушение радиального подшипника'),
(2, '2024-05-02 09:00', 'уплотнение', 'Утечка через торцевое уплотнение вала'),
(3, '2024-02-20 06:00', 'перегрев',   'Перегрев обмотки электродвигателя'),
(4, '2024-06-10 18:00', 'кавитация',  'Кавитационный износ рабочего колеса'),
(5, '2024-04-25 11:00', 'подшипник',  'Износ упорного подшипника');

INSERT INTO deliveries (route, delivery_date, volume_tons, cost_rub, delay_hours, weather, distance_km, driver_id)
SELECT
    routes.route,
    (DATE '2024-01-01' + (RANDOM() * 364)::INT)::date,
    ROUND((20 + RANDOM() * 80)::numeric, 1),
    ROUND(((routes.base_cost_km * routes.dist_km) * (0.9 + RANDOM() * 0.3))::numeric, 0),
    GREATEST(0, CASE
        WHEN weathers.weather IN ('снег', 'буря', 'туман') THEN (RANDOM() * 8)
        WHEN weathers.weather = 'дождь' THEN (RANDOM() * 3)
        ELSE CASE WHEN RANDOM() < 0.1 THEN RANDOM() * 2 ELSE 0 END
    END),
    weathers.weather,
    routes.dist_km,
    (1 + (RANDOM() * 9)::INT)
FROM (VALUES
    ('Тюмень-Нефтеюганск',   850.0, 45.0),
    ('Тюмень-Сургут',        700.0, 42.0),
    ('Сургут-Ханты-Мансийск',250.0, 55.0),
    ('Нефтеюганск-Пыть-Ях',  120.0, 60.0),
    ('Тюмень-Тобольск',      250.0, 38.0)
) routes(route, dist_km, base_cost_km)
CROSS JOIN (VALUES ('ясно'), ('облачно'), ('дождь'), ('снег'), ('туман'), ('буря')) weathers(weather)
CROSS JOIN generate_series(1, 17) AS gs(n);
