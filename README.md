# Big Data & ML — Аналитический Pipeline

**Дисциплина:** Семинар наставника  
**Тема:** Big Data и ML  
**Преподаватель:** Владислав Шевченко

## Архитектура

```
PostgreSQL → ETL → MinIO (S3/Parquet) → Jupyter (обработка+ML) → витрины PostgreSQL → Superset
```

## Стек

| Сервис | Адрес | Логин |
|--------|-------|-------|
| PostgreSQL | localhost:5432 | admin / admin123 |
| MinIO Console | http://localhost:9001 | minioadmin / minioadmin123 |
| Jupyter Lab | http://localhost:8888 | token: `jupyter123` |
| Apache Superset | http://localhost:8088 | admin / admin123 |

## Быстрый старт

```bash
# 1. Клонировать репозиторий
git clone <repo-url>
cd <repo-dir>

# 2. Запустить всю инфраструктуру
docker compose up -d

# 3. Дождаться старта (~2-3 минуты)
docker compose ps

# 4. Запустить ETL
docker exec jupyter python /home/jovyan/etl/extract_to_minio.py

# 5. Открыть Jupyter и запустить ноутбуки по порядку
# http://localhost:8888 (token: jupyter123)
```

## Структура проекта

```
.
├── docker-compose.yml          # Инфраструктура (PostgreSQL, MinIO, Jupyter, Superset)
├── sql/
│   ├── 01_create_tables.sql    # DDL: схема таблиц
│   └── 02_insert_data.sql      # Синтетические данные (PostgreSQL generate_series)
├── etl/
│   └── extract_to_minio.py     # ETL: PostgreSQL → MinIO (Parquet + партиционирование)
├── notebooks/
│   ├── 01_analytics.ipynb      # Задание 1: аналитика добычи
│   ├── 02_ml_flow_rate.ipynb   # Задание 2: ML прогноз дебита
│   ├── 03_anomalies.ipynb      # Задание 3: аномалии насосов
│   └── 04_logistics.ipynb      # Задание 4: логистика и поставки
├── superset/
│   ├── superset_config.py      # Конфиг Superset
│   └── SUPERSET_SETUP.md       # Инструкция по настройке дашбордов
└── README.md
```

## Описание таблиц

| Таблица | Описание | Строк |
|---------|----------|-------|
| `wells` | Справочник скважин (10 шт.) | 10 |
| `production` | Ежедневная добыча за 2024 | ~3650 |
| `telemetry` | Телеметрия скважин каждые 6ч | ~14600 |
| `well_targets` | Агрегат для ML | ~3650 |
| `pump_sensors` | Датчики 5 насосов (1ч) | ~21900 |
| `pump_failures` | Журнал отказов | 5 |
| `deliveries` | Поставки за 2024 | ~510 |

## Выполненные задания

### Задание 1 — Аналитика добычи (`01_analytics.ipynb`)
- Очистка NULL + фильтрация выбросов (IQR)
- Агрегация добычи по дням и по скважинам
- Feature engineering: avg_pressure, avg_temperature, downtime_coef
- Партиционированная выгрузка в MinIO (Parquet, год/месяц)
- KPI по скважинам: средний дебит, % простоя
- Анализ: лучшие/худшие скважины, корреляция давления с дебитом
- Витрины: `mart_daily_production`, `mart_well_kpi`

### Задание 2 — Прогноз дебита ML (`02_ml_flow_rate.ipynb`)
- Dataset: агрегация telemetry → день + лаговые фичи
- Модели: LinearRegression, Ridge, RandomForest, GradientBoosting
- Метрики: MAE, RMSE, R²
- Grafik: Actual vs Predicted, ошибка по времени, feature importance
- Витрина: `mart_ml_predictions`

### Задание 3 — Аномалии и отказы (`03_anomalies.ipynb`)
- Z-score (порог 3σ) по каждому насосу
- Isolation Forest (contamination=3%)
- Метка: отказ в течение 7 дней
- Модель: RandomForestClassifier (ROC-AUC)
- Risk Score по насосам
- Витрина: `mart_failures`

### Задание 4 — Логистика (`04_logistics.ipynb`)
- Анализ задержек: по погоде, расстоянию, маршруту
- Cost per km по маршрутам и водителям
- KPI водителей: composite rating
- Модель предсказания задержки
- Витрины: `mart_logistics`, `mart_driver_kpi`

## Данные в MinIO

```
oilfield-raw/
  raw/wells/
  raw/production/year=2024/month=01/ ... /month=12/
  raw/telemetry/year=2024/month=01/day=01/ ...
  raw/pump_sensors/pump_id=1/ ...

oilfield-processed/
  marts/mart_daily_production/
  marts/mart_well_kpi/
  marts/mart_ml_predictions/
  marts/mart_failures/
  marts/mart_logistics/
  marts/mart_driver_kpi/
```

## Superset

Инструкция по настройке дашбордов: [superset/SUPERSET_SETUP.md](superset/SUPERSET_SETUP.md)

Создать подключение к PostgreSQL (host=`postgres`, db=`oilfield`)  
и добавить витрины как датасеты.
