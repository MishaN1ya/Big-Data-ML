# Настройка Apache Superset

## 1. Запуск (после `docker compose up -d`)

Открыть: http://localhost:8088  
Логин: `admin` / `admin123`

## 2. Подключение к PostgreSQL

**Settings → Database Connections → + DATABASE**

| Поле | Значение |
|------|----------|
| Тип | PostgreSQL |
| Host | postgres |
| Port | 5432 |
| Database | oilfield |
| Username | admin |
| Password | admin123 |

## 3. Создание датасетов (Datasets → + DATASET)

Добавить все витрины из PostgreSQL:

| Таблица | Описание |
|---------|----------|
| `mart_daily_production` | Суммарная добыча по дням |
| `mart_well_kpi` | KPI скважин |
| `mart_production_full` | Полный датасет добычи с телеметрией |
| `mart_ml_predictions` | Прогнозы дебита vs факт |
| `mart_failures` | Аномалии насосов и risk score |
| `mart_logistics` | Поставки с cost/km |
| `mart_driver_kpi` | KPI по водителям |

## 4. Создание чартов

### Задание 1: Аналитика добычи

**Chart 1 — Line Chart: добыча по времени**
- Dataset: `mart_daily_production`
- X-axis: `production_date`
- Metrics: `SUM(total_oil)`
- Color: серия `field`

**Chart 2 — Bar Chart: топ скважин**
- Dataset: `mart_well_kpi`
- X-axis: `well_name`
- Metrics: `AVG(avg_oil_rate)`
- Sort: descending

**Chart 3 — Heatmap: давление vs дебит**
- Dataset: `mart_production_full`
- X-axis: `avg_pressure` (bin)
- Y-axis: `oil_rate` (bin)
- Metric: `COUNT(*)`

### Задание 2: ML прогноз

**Chart 4 — Line Chart: Actual vs Predicted**
- Dataset: `mart_ml_predictions`
- X-axis: `production_date`
- Metrics: `AVG(actual_oil_rate)`, `AVG(predicted_oil_rate)`

**Chart 5 — Bar Chart: ошибка по времени**
- Dataset: `mart_ml_predictions`
- X-axis: `production_date`
- Metric: `AVG(error)`

### Задание 3: Аномалии

**Chart 6 — Line Chart: аномалии по времени**
- Dataset: `mart_failures`
- X-axis: `ts`
- Metrics: `SUM(anomaly_any)`, `AVG(vibration)`

**Chart 7 — Bar Chart: Risk Score по насосам**
- Dataset: `mart_failures`
- X-axis: `pump_id`
- Metric: `AVG(risk_score)`

### Задание 4: Логистика

**Chart 8 — Scatter: Delay vs Weather**
- Dataset: `mart_logistics`
- X-axis: `weather`
- Metric: `AVG(delay_hours)`

**Chart 9 — Scatter: Cost vs Distance**
- Dataset: `mart_logistics`
- X-axis: `distance_km`
- Y-axis: `cost_rub`

**Chart 10 — Bar Chart: KPI по водителям**
- Dataset: `mart_driver_kpi`
- X-axis: `driver_id`
- Metrics: `AVG(pct_delayed)`, `AVG(rating)`

## 5. Сборка Dashboard

**Dashboards → + DASHBOARD**

Перетащить все 10 чартов на dashboard, сгруппировать по заданиям.
