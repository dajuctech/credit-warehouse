-- Phase 8 — Build ML feature table. See PRD §Phase 8.

CREATE OR REPLACE TABLE `de-zoomcamp-2025-12345.credit_risk.loans_ml_features` (
    annual_inc      FLOAT64,
    loan_amnt       FLOAT64,
    int_rate        FLOAT64,
    dti             FLOAT64,
    delinq_2yrs     INT64,
    grade           STRING,
    sub_grade       STRING,
    home_ownership  STRING,
    emp_length      STRING,
    purpose         STRING,
    default_flag    INT64
) AS (
    SELECT
        CAST(annual_inc     AS FLOAT64),
        CAST(loan_amnt      AS FLOAT64),
        CAST(int_rate       AS FLOAT64),
        CAST(dti            AS FLOAT64),
        CAST(delinq_2yrs    AS INT64),
        CAST(grade          AS STRING),
        CAST(sub_grade      AS STRING),
        CAST(home_ownership AS STRING),
        CAST(emp_length     AS STRING),
        CAST(purpose        AS STRING),
        CAST(default_flag   AS INT64)
    FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`
    WHERE default_flag IS NOT NULL
      AND annual_inc   IS NOT NULL
      AND int_rate     IS NOT NULL
      AND dti          IS NOT NULL
      AND grade        IS NOT NULL
);

SELECT
    COUNT(*)                                    AS total_records,
    SUM(default_flag)                           AS total_defaults,
    ROUND(100.0 * SUM(default_flag)/COUNT(*),2) AS overall_default_rate_pct,
    ROUND(AVG(annual_inc), 0)                   AS avg_annual_income,
    ROUND(AVG(int_rate), 2)                     AS avg_interest_rate,
    ROUND(AVG(dti), 2)                          AS avg_dti
FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`;
