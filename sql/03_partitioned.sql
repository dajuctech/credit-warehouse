-- Phase 4 — Partitioned table (by issue_date, monthly). See PRD §Phase 4.

CREATE OR REPLACE TABLE `de-zoomcamp-2025-12345.credit_risk.loans_partitioned`
PARTITION BY DATE_TRUNC(issue_date, MONTH)
AS
SELECT
    id,
    issue_d                             AS issue_date,
    CAST(loan_amnt   AS NUMERIC)        AS loan_amnt,
    CAST(funded_amnt AS NUMERIC)        AS funded_amnt,
    CAST(int_rate    AS NUMERIC)        AS int_rate,
    grade,
    sub_grade,
    CAST(annual_inc  AS NUMERIC)        AS annual_inc,
    loan_status,
    CAST(dti         AS NUMERIC)        AS dti,
    CAST(delinq_2yrs AS INTEGER)        AS delinq_2yrs,
    purpose,
    home_ownership,
    emp_length,
    CAST(default_flag AS INTEGER)       AS default_flag
FROM `de-zoomcamp-2025-12345.credit_risk.external_loan_data`
WHERE loan_status IN ('Fully Paid', 'Charged Off', 'Default')
  AND annual_inc IS NOT NULL
  AND loan_amnt  IS NOT NULL;

SELECT
    table_name,
    partition_id,
    total_rows,
    total_logical_bytes
FROM `credit_risk.INFORMATION_SCHEMA.PARTITIONS`
WHERE table_name = 'loans_partitioned'
ORDER BY partition_id;
