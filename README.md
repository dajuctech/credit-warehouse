# Credit Risk Data Warehouse — BigQuery, BQML & TensorFlow Serving

**Module 03 of the [DataTalksClub Data Engineering Zoomcamp](https://github.com/DataTalksClub/data-engineering-zoomcamp).**
A serverless data warehouse + ML deployment that turns the 855,502 Lending Club loans [Module 02](../../02-workflow-orchestration/credit-orchestration/) MERGEd into BigQuery into a live default-prediction REST API. Native columnar tables (partitioned + clustered), a logistic-regression model trained in pure SQL via BigQuery ML, per-feature explanations for every credit decision, and the trained model containerised behind TensorFlow Serving — all in one module.

**Carry-forward story:** Module 02 left the BigQuery dataset `credit_risk_data.loan_applications` filled with 855k rows across 24 monthly partitions. Module 03 picks up exactly there — restructuring that flat table into a properly partitioned + clustered warehouse, then training, evaluating, explaining, tuning, and deploying a default-prediction model on top of it. Storage, query, and ML all live inside BigQuery; only the final REST API leaves the warehouse.

---

## The Business Problem

A credit risk team needs three things the warehouse alone can't give them:

1. **Fast, predictable queries** — analysts running "default rate by grade for last quarter" 50 times a day shouldn't scan 600 MB each time. Storage layout (partitioning + clustering) decides whether each query costs $0.01 or $1.00.
2. **A defaultable-loan score per applicant** — not just historical aggregates, but a calibrated probability of default for any new loan profile.
3. **Explainability for every decision** — when an application is declined, regulators (and the applicant) want to know *which features* pushed the model toward "high risk". This is reason-codes territory.

This module delivers all three on a single, serverless stack — no servers to provision, no separate ML platform, no data leaving the warehouse until the final deployment step.

---

## Architecture

![System architecture — GCS data lake → BigQuery warehouse + BQML → SavedModel → TF Serving in Docker → REST API](docs/images/architecture.png)

Two flows in one stack: a **warehouse pipeline** (GCS → external table → three native tables with progressively more partitioning/clustering → ML feature table) and an **ML pipeline** (BQML logistic regression → `ML.EVALUATE` → `ML.PREDICT` + `ML.EXPLAIN_PREDICT` → `bq extract` → GCS → Docker + TF Serving → REST API). Everything except the final container lives inside BigQuery — no separate ML platform, no data export until the model is shipped.

---

## Tech Stack

| Tool | Why |
|---|---|
| **BigQuery** | Serverless columnar warehouse — pay-per-byte, no infra, scales to terabytes without tuning |
| **BigQuery ML** | Train logistic regression directly in SQL — no Python, no data export, automatic one-hot encoding for STRINGs |
| **Google Cloud Storage** | Raw data lake — 24 monthly CSVs the warehouse reads via external table |
| **TensorFlow Serving** | Production model server — REST API on port 8501, version-aware, hot-swappable |
| **Docker** | Containerised serving — same binary on laptop and prod |
| **`bq` CLI + `gcloud storage`** | Model extract from BigQuery to GCS, then GCS → local disk |
| **`gcloud`** | Auth, project config, ADC for the Python SDK |
| **Python 3.13 + pandas** | One-time partitioning of the Module 01 CSV into 24 monthly files |
| **uv** | Reproducible Python env with lockfile |
| **`curl`** | The final test — JSON POST → JSON prediction |

---

## Dataset

Same [Lending Club Loan Dataset](https://www.kaggle.com/datasets/wordsforthewise/lending-club) as Modules 01–02 — 855,502 loans issued 2015–2016, with full borrower profile, loan terms, repayment history, and outcome.

Key columns this module uses:

| Column | Role | Notes |
|---|---|---|
| `issue_date` | partition key | One partition per month (24 total) |
| `grade` | cluster key | A–G; the single strongest credit-risk signal in the data |
| `sub_grade` | feature | A1–G5; finer-grained risk tier |
| `int_rate` | feature | Already cleaned in Module 01 — `%` stripped, cast to NUMERIC |
| `annual_inc` | feature | Borrower's stated annual income |
| `loan_amnt` | feature | Loan amount requested |
| `dti` | feature | Debt-to-income ratio |
| `delinq_2yrs` | feature | Delinquencies in past 2 years |
| `home_ownership` | feature | RENT / OWN / MORTGAGE / OTHER |
| `emp_length` | feature | Employment length in years |
| `purpose` | feature | Reason for the loan |
| `default_flag` | **label** | 0 = Fully Paid, 1 = Charged Off / Default (derived) |

After filtering NULLs in the feature columns: **~840,000 rows** make it into the ML feature table.

---

## How to Run It

### Prerequisites

- A GCP project with the BigQuery API + Cloud Storage API enabled
- `gcloud` CLI installed (`brew install --cask google-cloud-sdk` on macOS), authenticated, and `gcloud config set project <your-project>` done
- `gcloud auth application-default login` run once (Python uses these credentials)
- Docker Desktop running
- `uv` installed (`curl -LsSf https://astral.sh/uv/install.sh | sh`)
- The 24 monthly CSVs from Module 02 (`02-workflow-orchestration/credit-orchestration/data/loans_YYYY-MM.csv.gz`) — or run `scripts/partition_by_month.py` once to build them from the Module 01 CSV
- A GCS bucket in your region (this project reuses Module 01's `<project-id>-credit-data-lake` in `europe-west2`)

### 1. Set the project values

Open every `sql/*.sql` file and replace `de-zoomcamp-2025-12345` with your GCP project ID. Similarly, update the bucket name in `scripts/upload_to_gcs.py` and the `uris = ['gs://...']` line in `sql/01_external_table.sql`.

### 2. Install Python deps + run the partitioning + upload

```bash
cd credit-warehouse
uv sync                                  # creates .venv with everything pinned
uv run python scripts/partition_by_month.py   # 855k → 24 monthly CSVs in data/partitioned/
uv run python scripts/upload_to_gcs.py        # ↑ → gs://.../lending-club/YYYY/MM/loans.csv
```

After this, 24 files live in `gs://<bucket>/lending-club/2015/01/loans.csv` … `2016/12/loans.csv`.

### 3. Build the warehouse — run SQL files in order

Open [BigQuery console](https://console.cloud.google.com/bigquery) and run each file in `sql/`. **Set the editor's region to match your bucket** before running (More → Query settings → Location type = Region → choose `europe-west2`). The dataset's region is permanent once created — co-locate it with the bucket to avoid egress.

| File | What it builds |
|---|---|
| `01_external_table.sql` | `credit_risk` dataset + `external_loan_data` (zero-copy view over GCS) |
| `02_non_partitioned.sql` | `loans_non_partitioned` — baseline native table |
| `03_partitioned.sql` | `loans_partitioned` — partitioned by `DATE_TRUNC(issue_date, MONTH)` |
| `04_clustered.sql` | `loans_partitioned_clustered` — partitioned **and** clustered by `grade` |
| `05_performance_comparison.sql` | Three identical-looking `COUNT(*) … WHERE grade='B'` queries — record the bytes scanned for each |
| `06_best_practices.sql` | Five common SQL patterns demonstrating column projection, `LIMIT`, CTEs, `APPROX_COUNT_DISTINCT` |

`sql/12_internals.sql` (an `INFORMATION_SCHEMA` tour — table sizes, columns, partitions, query history) is read-only and costs ~0 bytes — run it any time after Step 3 to inspect what BigQuery has built.

### 4. Train, evaluate, predict, tune

| File | What it does |
|---|---|
| `07_ml_table.sql` | `loans_ml_features` — typed, NULL-filtered feature table |
| `08_ml_model.sql` | Trains `default_prediction_model` (logistic regression, `l1=l2=0.1`) — ~1 min 18 sec |
| `09_ml_evaluate.sql` | `ML.EVALUATE` on the held-out test set — returns AUC, precision, recall, F1, log loss |
| `10_ml_predict.sql` | `ML.PREDICT` for batch scoring **plus** `ML.EXPLAIN_PREDICT` for per-loan reason codes |
| `11_ml_hyperparams.sql` | Trains `default_model_tuned` over 6 trials of `l1_reg=hparam_range(0,1)` × `l2_reg=hparam_candidates([0,0.1,1,10])`, plus a head-to-head comparison |

After Steps 3 + 4, the `credit_risk` dataset contains 5 tables and 2 trained models:

![BigQuery sidebar showing the credit_risk dataset with 5 tables and 2 trained models](docs/images/01-bigquery-tables.png)

### 5. Export + deploy the model behind TF Serving

From `credit-warehouse/` in your terminal:

```bash
# A — extract the trained SavedModel from BigQuery into GCS
bq --project_id=<your-project-id> --location=europe-west2 extract \
   -m credit_risk.default_prediction_model \
   gs://<your-bucket>/credit-risk-model/default_model

# B — pull into TF Serving's required {model}/{version}/ layout
mkdir -p serving_dir/default_model/1
gcloud storage cp -r \
  gs://<your-bucket>/credit-risk-model/default_model/* \
  serving_dir/default_model/1/

# C — run TF Serving (detached, port 8501)
docker pull tensorflow/serving
docker run -d --rm \
  -p 8501:8501 \
  --mount type=bind,source="$(pwd)/serving_dir/default_model",target=/models/default_model \
  -e MODEL_NAME=default_model \
  --name credit-risk-serving \
  tensorflow/serving

docker logs credit-risk-serving 2>&1 | tail
# Look for: "Successfully loaded servable version {name: default_model version: 1}"
```

### 6. Hit the live API

```bash
# Sanity check — model loaded and AVAILABLE?
curl http://localhost:8501/v1/models/default_model

# A real prediction — mid-risk grade-C borrower
curl -X POST http://localhost:8501/v1/models/default_model:predict \
  -H "Content-Type: application/json" \
  -d '{
    "instances": [
      {
        "annual_inc": 65000.0,
        "loan_amnt": 15000.0,
        "int_rate": 14.5,
        "dti": 22.3,
        "delinq_2yrs": 0,
        "grade": "C",
        "sub_grade": "C3",
        "home_ownership": "RENT",
        "emp_length": "3 years",
        "purpose": "debt_consolidation"
      }
    ]
  }'
```

Response (verified on this build):

```json
{
  "predictions": [{
    "predicted_default_flag": ["0"],
    "default_flag_values": ["1", "0"],
    "default_flag_probs": [0.2578, 0.7422]
  }]
}
```

**25.78% default probability** — closely matching the grade-C actual default rate (24.07%) from the calibration table below.

![Terminal — curl POST to localhost:8501 returning a 0.2578 default probability for a grade-C borrower](docs/images/05-curl-prediction.png)

### 7. Stop the container

```bash
docker stop credit-risk-serving
```

The `--rm` flag means it removes itself; no manual cleanup needed.

---

## Headline Results

### Partitioning + clustering — bytes scanned for a "grade B in June 2016" query

| Table | Storage layout | Bytes scanned | Reduction |
|---|---|---|---|
| `loans_non_partitioned` | flat | **27.42 MB** | baseline |
| `loans_partitioned` | by month | **870.67 KB** | **32× smaller** (partition pruning) |
| `loans_partitioned_clustered` | by month + grade | **870.67 KB** | tied with above on this query |

Clustering didn't beat partitioning here because the single-month, single-grade slice already fits in BigQuery's minimum block size. The win shows up on wider-scope queries.

![BigQuery results panel showing the same query against three storage layouts — partitioned and clustered run identical, ~32× cheaper than non-partitioned](docs/images/02-bytes-scanned-comparison.png)

*This screenshot was taken with one extra column (`MAX(dti)`) for cache-busting, so the absolute bytes (37.62 MB / 1.17 MB / 1.17 MB) differ slightly from the headline table, but the **ratio is identical** — partition pruning yields a ~32× reduction. The lesson is the ratio, not the absolute number.*

### Model evaluation

| Metric | Default model | Tuned model | Reading |
|---|---|---|---|
| ROC-AUC | 0.7094 | **0.7113** | Solid — model meaningfully separates defaulters from non-defaulters |
| Precision | 0.5452 | **0.5843** | When the model says "default", it's right ~55–58% of the time |
| Recall | **0.0739** | 0.0473 | ⚠ Only ~5–7% of actual defaults caught — model is too conservative at the 0.5 threshold |
| F1 | **0.130** | 0.087 | Recall-bound |
| Log loss | 0.476 | — | Probabilities reasonably calibrated |

![ML.EVALUATE result row: precision 0.5452, recall 0.0739, accuracy 0.7872, f1_score 0.1301, log_loss 0.4755, roc_auc 0.7094](docs/images/03-ml-evaluate.png)

### Calibration — predicted vs actual default rate by grade

| Grade | Total loans | Actual default rate | Predicted rate | Notes |
|---|---:|---:|---:|---|
| A | 120,844 | 6.23% | 0.00% | Severely under-flags |
| B | 195,904 | 14.43% | 0.00% | Missed all 28k defaults |
| C | 191,389 | **24.07%** | 0.01% | (Our `curl` test loan scored 25.78% — matches actual within 1.7pp) |
| D | 94,242 | 33.83% | 0.03% | |
| E | 47,074 | 42.86% | 6.68% | Model finally engages |
| F | 15,266 | 52.12% | **81.57%** | Over-flagging |
| G | 3,892 | 55.88% | **99.31%** | Almost everything called default |

![Calibration table — predicted vs actual default rate by grade A through G, showing the bimodal collapse: A–D near 0%, F/G over 80%](docs/images/04-calibration-by-grade.png)

The model collapsed into a **bimodal grade-based rule** (grade ≤ E → not default; grade ≥ F → default). Hyperparameter tuning didn't fix this — it traded recall for precision along the same AUC frontier. The real recall fix is **decision-threshold tuning** (`STRUCT(0.2 AS threshold)` in `ML.PREDICT`) or a different model class (boosted trees — `model_type = 'boosted_tree_classifier'`).

---

## Project Structure

```
credit-warehouse/
├── pyproject.toml                            # uv project — Python 3.13
├── uv.lock                                   # pinned versions
├── .python-version                           # 3.13
├── .gitignore                                # data/, .venv/, serving_dir/, .env
├── scripts/
│   ├── partition_by_month.py                 # Module 01 CSV → 24 monthly CSVs
│   └── upload_to_gcs.py                      # local monthly CSVs → GCS
├── sql/
│   ├── 01_external_table.sql                 # GCS-backed read-through table
│   ├── 02_non_partitioned.sql                # baseline native table
│   ├── 03_partitioned.sql                    # PARTITION BY DATE_TRUNC(..., MONTH)
│   ├── 04_clustered.sql                      # PARTITION + CLUSTER BY grade
│   ├── 05_performance_comparison.sql         # 3-way bytes-scanned comparison
│   ├── 06_best_practices.sql                 # 5 cost + perf patterns
│   ├── 07_ml_table.sql                       # typed, NULL-filtered feature table
│   ├── 08_ml_model.sql                       # CREATE MODEL — logistic regression
│   ├── 09_ml_evaluate.sql                    # ML.EVALUATE on held-out test set
│   ├── 10_ml_predict.sql                     # ML.PREDICT + ML.EXPLAIN_PREDICT
│   ├── 11_ml_hyperparams.sql                 # 6-trial L1/L2 search + comparison
│   └── 12_internals.sql                      # INFORMATION_SCHEMA tour
├── data/                                     # local monthly CSVs (gitignored)
├── serving_dir/                              # TF Serving model dir (gitignored)
│   └── default_model/1/                      # version 1 — saved_model.pb, variables/, assets/
├── LICENSE
└── README.md
```

---

## How This Maps to Real Credit Risk Work

| In this project | In a real risk team |
|---|---|
| Partition by `issue_date`, cluster by `grade` | Storage layout chosen to match the actual query patterns analysts run daily |
| `ML.PREDICT` batch scoring | Nightly batch scoring of the loan book — millions of accounts re-scored per night |
| `ML.EXPLAIN_PREDICT` reason codes | Adverse-action notices required by FCRA / regulator (e.g. "denied because dti high, grade low") |
| `roc_auc = 0.71` baseline | Realistic starting point for a logistic regression on tabular credit data |
| Bimodal collapse on regularised logreg | The reason production credit shops use boosted trees, not logreg, for binary default prediction |
| TF Serving in Docker | Real-time scoring for online applications — score a loan in <50ms, no warehouse query needed |
| Model export to GCS | Model versioning + rollback — version `1`, `2`, … in TF Serving's directory tree |

---

## What I Learned

By the end of this module I could:

- **Explain BigQuery's cost model in one sentence:** you pay for bytes read per column, not rows scanned. That single rule explains why `SELECT *` + `LIMIT 10` cost 105 MB while `SELECT id, grade … LIMIT 10` costs <1 MB on the same table.
- **Pick partition vs cluster correctly:** partition by the column you filter by in 80%+ of queries (date), cluster by what you filter by *next* (grade). Partition pruning removes whole months; clustering removes blocks within a month.
- Distinguish **`l1_reg` vs `l2_reg`** — L1 zeros out small weights (kills features), L2 shrinks all weights proportionally. The first model used `l1=0.1`, which is what produced the bimodal grade-only behaviour.
- **Read an evaluation table for what's missing**, not just what's there: `accuracy = 0.787` looked great until I noticed the baseline ("always predict no default") already gets ~79% on a dataset where 21% of loans default. For imbalanced data, accuracy is the wrong metric.
- Use `ML.EXPLAIN_PREDICT` to produce **per-loan reason codes** — `sub_grade=-0.57, grade=-0.51, int_rate=-0.33` for every grade-A1 loan I sampled, all pushing toward "not default." That's the credit-decision audit trail regulators expect.
- Use `bq extract -m` to move a trained model out of BigQuery as a TensorFlow SavedModel, then serve it under TF Serving's required `{model}/{version}/` directory structure — and verify the round-trip with one `curl`.

### The 6 gotchas this build surfaced

These aren't in the slides. Each one cost time the first time it bit me; documenting them so future-me doesn't repeat them.

1. **BigQuery dataset location is permanent.** Creating in `EU` and then trying to query a `europe-west2` bucket throws `Location specified in query europe-west2 is not consistent with current execution region US`. Fix: in the BigQuery UI, **More → Query settings → Location type = Region → `europe-west2` → Save**. Set once per query tab.
2. **GCS URIs allow exactly one `*`.** `gs://bucket/lending-club/*/*/loans.csv` fails with `Using multiple asterisks … is not supported`. Use a single `*` glob: `gs://bucket/lending-club/*`.
3. **`PARSE_DATE` fails on already-parsed dates.** Module 01's CSV cleaning had already converted `issue_d` to ISO format, so BigQuery's auto-schema picked it up as a `DATE`. Calling `PARSE_DATE('%b-%Y', issue_d)` on a DATE column throws `Argument 2: Unable to coerce type DATE to expected type STRING`. Just rename: `SELECT issue_d AS issue_date`.
4. **The "all three layouts scanned identical 7.01 MB" trap.** First-pass comparison queries (only `issue_date` + `grade` columns, full 2-year date range) all returned the same bytes. Looked like partitioning/clustering had failed; actually it revealed the columnar pricing rule. The proper comparison reads 4 columns and uses a 1-month filter — then bytes drop from 27 MB → 870 KB.
5. **`ML.EVALUATE` on a tuned model needs explicit eval data.** Non-tuned models auto-store a held-out test split; tuned models don't, so `ML.EVALUATE(MODEL …)` with no second argument throws `The model was not evaluated during training`. Fix: pass eval data as the second argument — `ML.EVALUATE(MODEL …, (SELECT * FROM features WHERE …))`.
6. **`INFORMATION_SCHEMA` paths are scope-sensitive.** Dataset views need the **project** prefix (`<project>.<dataset>.INFORMATION_SCHEMA.COLUMNS`); region-scoped views need a `region-XXX.INFORMATION_SCHEMA.JOBS_BY_USER` prefix; `TABLE_STORAGE` is project-scoped *and* needs the `bigquery.resourceViewer` IAM role. Workaround for table sizes without IAM: query the legacy `<project>.<dataset>.__TABLES__` view.

---

## Next Steps (Modules 4+)

This module produces the partitioned + clustered warehouse and a deployable model. From here:

- **Module 4 — Analytics Engineering with dbt:** the three storage tables and the ML feature table become source models for staging → marts → exposures. The bimodal-prediction problem becomes a dbt test (`predicted_default_rate_pct vs actual_default_rate_pct` per grade, threshold-bounded).
- **Module 5 — Batch processing with Spark:** rebuild the partitioning + clustering pipeline in PySpark for the cases where your warehouse is *not* BigQuery (e.g. Snowflake / Databricks on S3).
- **Module 6 — Streaming:** real-time scoring at loan-application time, calling this same TF Serving endpoint from a streaming consumer.

### What I'd add if this were a production deploy

- **Boosted trees instead of logreg** — `model_type = 'boosted_tree_classifier'` in BQML usually moves the recall floor up materially on tabular credit data.
- **Threshold tuning** — `ML.PREDICT(..., STRUCT(0.2 AS threshold))` would boost recall at the cost of precision; the choice depends on the cost of a missed default vs the cost of a false flag.
- **Authentication on the serving endpoint** — TF Serving has no auth by default; production needs an Envoy / nginx in front, or move to Vertex AI Endpoints which handles auth + autoscaling natively.
- **Monitoring** — TF Serving exposes Prometheus metrics; alerting on prediction-rate drops + p99 latency.
- **Model registry** — push successive versions into `serving_dir/default_model/{1,2,3}/`; TF Serving hot-swaps the latest by default.

---

## Author

**Name:** Daniel Jude
**Programme:** DataTalksClub — Data Engineering Zoomcamp
**Module:** 03 — Data Warehouse and BigQuery
**Domain:** Credit Risk / Fintech
**Dataset:** Lending Club Loan Data (continued from Modules 01–02)
**GitHub:** https://github.com/dajuctech

---

## License

[MIT](LICENSE). Lending Club data is publicly available under [Kaggle's terms](https://www.kaggle.com/datasets/wordsforthewise/lending-club).
