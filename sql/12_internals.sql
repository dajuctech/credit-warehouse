-- Phase 7 — BigQuery internals via INFORMATION_SCHEMA.
-- All queries here read METADATA only and cost 0 bytes (or near 0).

------------------------------------------------------------
-- I1 — All tables in the credit_risk dataset, with row counts + storage size
------------------------------------------------------------
-- Note: TABLE_STORAGE shows logical & physical bytes per table.
-- Use this to see how much disk each of the three tables actually consumes.
-- Uses the legacy dataset-level __TABLES__ view, which works without
-- project-level IAM (unlike INFORMATION_SCHEMA.TABLE_STORAGE).
SELECT
    table_id                            AS table_name,
    row_count                           AS total_rows,
    ROUND(size_bytes / 1024 / 1024, 2)  AS size_mb,
    TIMESTAMP_MILLIS(creation_time)     AS created_at,
    TIMESTAMP_MILLIS(last_modified_time) AS last_modified
FROM `de-zoomcamp-2025-12345.credit_risk.__TABLES__`
WHERE table_id IN (
    'loans_non_partitioned',
    'loans_partitioned',
    'loans_partitioned_clustered'
)
ORDER BY table_id;

------------------------------------------------------------
-- I2 — Columns of loans_partitioned_clustered with data types
------------------------------------------------------------
-- This is what BigQuery's "schema" tab in the UI shows you — but you can
-- query it programmatically. Useful for downstream tools (dbt, etc.).
SELECT
    column_name,
    data_type,
    is_nullable,
    ordinal_position
FROM `de-zoomcamp-2025-12345.credit_risk.INFORMATION_SCHEMA.COLUMNS`
WHERE table_name = 'loans_partitioned_clustered'
ORDER BY ordinal_position;

------------------------------------------------------------
-- I3 — Partitions of loans_partitioned_clustered
------------------------------------------------------------
-- One row per (year, month) partition. The row counts here should match
-- the per-month counts pandas printed during Phase 1.
SELECT
    partition_id,
    total_rows,
    ROUND(total_logical_bytes / 1024 / 1024, 2) AS partition_mb,
    last_modified_time
FROM `de-zoomcamp-2025-12345.credit_risk.INFORMATION_SCHEMA.PARTITIONS`
WHERE table_name = 'loans_partitioned_clustered'
ORDER BY partition_id;

------------------------------------------------------------
-- I4 — Jobs run today (proof that BigQuery records query history per project)
------------------------------------------------------------
-- Shows your own queries from the last day with the bytes they processed.
-- Great way to spot expensive queries running in production.
SELECT
    creation_time,
    user_email,
    job_type,
    statement_type,
    ROUND(total_bytes_processed / 1024 / 1024, 2) AS mb_processed,
    SUBSTR(query, 1, 80) AS query_preview
FROM `region-europe-west2`.INFORMATION_SCHEMA.JOBS_BY_USER
WHERE creation_time >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 DAY)
  AND total_bytes_processed IS NOT NULL
ORDER BY total_bytes_processed DESC
LIMIT 20;
