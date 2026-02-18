# 🔍 Fraud Detection Data Pipeline

A production-grade **Snowflake + dbt** data pipeline that implements a
**medallion architecture** (Bronze → Silver → Gold) for real-time fraud
detection analytics. The pipeline ingests raw transaction data, applies data
quality validation, engineers fraud-specific features, and outputs ML-ready
datasets and dashboard metrics.

## Tech Stack

| Technology      | Purpose                                                   |
| --------------- | --------------------------------------------------------- |
| **Snowflake**   | Cloud data warehouse — storage, compute, and data sharing |
| **dbt Core**    | Data transformation framework — models, tests, docs       |
| **Python 3.9+** | dbt runtime environment                                   |
| **SQL**         | Transformation logic (Snowflake SQL dialect)              |

## Architecture

```
                  ┌─────────────────────────────────────────────────────┐
                  │                  SNOWFLAKE                         │
                  │                                                     │
S3 / Snowpipe     │  ┌──────────┐   ┌──────────┐   ┌──────────────┐   │
─────────────────►│  │  BRONZE  │──►│  SILVER  │──►│     GOLD     │   │
Raw CSV/JSON      │  │          │   │          │   │              │   │
                  │  │ • Type   │   │ • Fact/  │   │ • Dashboard  │   │
                  │  │   casting│   │   Dim    │   │   Metrics    │   │
                  │  │ • DQ     │   │ • Risk   │   │ • ML Feature │   │
                  │  │   flags  │   │   Tiers  │   │   Table      │   │
                  │  │ • Audit  │   │ • Vel-   │   │ • Real-Time  │   │
                  │  │   cols   │   │   ocity  │   │   Detection  │   │
                  │  └──────────┘   └──────────┘   └──────────────┘   │
                  └─────────────────────────────────────────────────────┘
                                        │
                                        ▼
                            ┌─────────────────────┐
                            │   Dashboards / ML   │
                            │   (BI Tools, Python) │
                            └─────────────────────┘
```

## Data Model DAG

```
sources.transactions_staging
        │
        ▼
  br_fraud_detection_raw_data_historical  (Bronze: Ingestion + DQ Flags)
        │
        ├──────────────────┬──────────────────┐
        ▼                  ▼                  ▼
  si_transactions_fact  si_users_dimension  si_devices_dimension
  (Silver: Enriched)    (Silver: User Dim)  (Silver: Device Dim)
        │                  │                  │
        ├──────────────────┼──────────────────┤
        ▼                  ▼                  ▼
  go_dashboard_metrics  go_user_behavior  go_merchant_risk
  go_real_time_fraud    go_predictive_model_features (Gold: Analytics)
```

## Project Structure

```
fraud_detection_pipeline/
├── dbt_project.yml         # Project config with medallion schema routing
├── packages.yml            # dbt packages (dbt_utils, dbt_expectations)
├── profiles.yml.example    # Snowflake connection template
├── requirements.txt        # Python dependencies (dbt-snowflake)
│
├── macros/
│   ├── generate_schema_name.sql   # Routes models to BRONZE/SILVER/GOLD schemas
│   ├── calculate_velocity_score.sql  # Rolling-window transaction velocity
│   └── classify_risk_tier.sql     # Parameterized risk classification
│
├── models/
│   ├── src/
│   │   └── sources.yml            # Source definitions with freshness checks
│   ├── bronze/
│   │   ├── br_fraud_detection_raw_data_historical.sql
│   │   └── schema.yml
│   ├── silver/
│   │   ├── si_transactions_fact.sql
│   │   ├── si_users_dimension.sql
│   │   ├── si_devices_dimension.sql
│   │   └── schema.yml
│   └── gold/
│       ├── go_fraud_detection_dashboard_metrics.sql
│       ├── go_merchant_risk_assessment.sql
│       ├── go_real_time_fraud_detection.sql
│       ├── go_user_behavior_metrics.sql
│       ├── go_predictive_model_features.sql
│       └── schema.yml
│
├── tests/
│   ├── custom_age_range.sql
│   ├── custom_transaction_amount_range.sql
│   ├── custom_fraud_rate_range.sql
│   ├── custom_risk_tier_values.sql
│   └── custom_composite_risk_score_range.sql
│
└── analyses/
    ├── fraud_trend_analysis.sql
    └── geographic_fraud_analysis.sql
```

## Key Features

### Medallion Architecture

- **Bronze**: Raw data ingestion with type casting, snake_case standardization,
  and data quality validation flags (`_dq_invalid_amount`, `_dq_invalid_age`,
  etc.)
- **Silver**: Fact/dimension modeling with engineered features — temporal
  extraction (hour, weekend, nighttime), risk tier classification, transaction
  velocity scoring, shared device detection
- **Gold**: Business-ready analytics — daily dashboard metrics with 7-day moving
  averages, merchant risk assessment, composite fraud scoring with recommended
  actions (BLOCK/REVIEW/MONITOR), and an ML feature table

### Custom Macros

| Macro                      | Purpose                                                                           |
| -------------------------- | --------------------------------------------------------------------------------- |
| `generate_schema_name`     | Layer-based schema routing (BRONZE → `BRONZE` schema, etc.)                       |
| `calculate_velocity_score` | Configurable rolling-window transaction velocity using Snowflake window functions |
| `classify_risk_tier`       | Parameterized risk classification with optional fraud history escalation          |

### Fraud Detection Signals

- **Transaction Velocity**: Rolling 24-hour transaction count per user
- **Composite Risk Score**: Weighted 0–100 score combining anomaly score, user
  risk, device sharing, temporal patterns, and velocity
- **Behavioral Segmentation**: Classifies users as FRAUDSTER,
  SUSPICIOUS_PATTERN, AT_RISK, POWER_USER, or NORMAL
- **Merchant Risk**: Fraud rate, risk tier, and high-risk merchant flagging
- **Device Intelligence**: Multi-user device sharing detection with device-level
  fraud rate

### Data Quality

- Bronze-layer validation flags for amounts, ages, anomaly scores, and required
  fields
- Source freshness monitoring (warn at 24h, error at 48h)
- 5 custom singular tests + schema-level tests across all layers
- Configurable thresholds via `dbt_project.yml` vars

## Setup

### Prerequisites

- Python 3.9+
- Snowflake account with a warehouse and database

### Installation

```bash
# Clone the repository
git clone https://github.com/yourusername/fraud-detection-pipeline.git
cd fraud-detection-pipeline

# Create and activate a Python virtual environment
python3 -m venv venv
source venv/bin/activate

# Install dbt and dependencies
pip install -r requirements.txt

# Configure Snowflake credentials
cp profiles.yml.example ~/.dbt/profiles.yml
# Edit ~/.dbt/profiles.yml with your Snowflake account details

# Or set environment variables
export SNOWFLAKE_ACCOUNT="your_account"
export SNOWFLAKE_USER="your_username"
export SNOWFLAKE_PASSWORD="your_password"

# Install dbt packages
dbt deps

# Verify connection
dbt debug
```

### Running the Pipeline

```bash
# Run all models
dbt run

# Run a specific layer
dbt run --select tag:bronze
dbt run --select tag:silver
dbt run --select tag:gold

# Run all tests
dbt test

# Generate and serve documentation
dbt docs generate
dbt docs serve

# Check source freshness
dbt source freshness
```

## Model Documentation

### Bronze Layer

| Model                                    | Description                                       | Materialization |
| ---------------------------------------- | ------------------------------------------------- | --------------- |
| `br_fraud_detection_raw_data_historical` | Raw data ingestion with type casting and DQ flags | Incremental     |

### Silver Layer

| Model                  | Description                                                        | Materialization |
| ---------------------- | ------------------------------------------------------------------ | --------------- |
| `si_transactions_fact` | Enriched transactions with temporal features, risk tiers, velocity | Incremental     |
| `si_users_dimension`   | User profiles with account age, age brackets, risk segments        | Incremental     |
| `si_devices_dimension` | Device profiles with sharing detection and fraud rates             | Incremental     |

### Gold Layer

| Model                                  | Description                                              | Materialization |
| -------------------------------------- | -------------------------------------------------------- | --------------- |
| `go_fraud_detection_dashboard_metrics` | Daily metrics with rolling averages and spike detection  | Table           |
| `go_merchant_risk_assessment`          | Merchant-level risk scoring and fraud rate analysis      | Incremental     |
| `go_real_time_fraud_detection`         | Composite risk scoring with BLOCK/REVIEW/MONITOR actions | Incremental     |
| `go_user_behavior_metrics`             | User behavioral analysis and fraud segmentation          | Incremental     |
| `go_predictive_model_features`         | ML-ready feature table with z-scores and ratio features  | Incremental     |

## Configuration

Key parameters are configurable in `dbt_project.yml`:

```yaml
vars:
    anomaly_score_high: 0.8 # Threshold for high-risk anomaly
    anomaly_score_moderate: 0.5 # Threshold for moderate-risk anomaly
    velocity_window_hours: 24 # Rolling window for velocity calculation
    max_valid_transaction_amount: 50000 # DQ upper bound for amounts
    min_valid_age: 13 # DQ lower bound for age
    max_valid_age: 120 # DQ upper bound for age
```
