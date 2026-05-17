-- Phase 6 — Best practices: cost + performance. See PRD §Phase 6.

-- 1. Select only the columns you need
SELECT id, grade, loan_amnt, default_flag
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`
WHERE issue_date = '2016-06-01';

-- 2. Always filter on partition + cluster columns
SELECT COUNT(*)
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`
WHERE issue_date BETWEEN '2015-01-01' AND '2016-12-31'
  AND grade = 'C';

-- 4. Preview with LIMIT
SELECT *
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`
LIMIT 10;

-- 6. CTE — filter both sides before joining
WITH high_risk_loans AS (
    SELECT id, grade, loan_amnt, default_flag
    FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`
    WHERE issue_date BETWEEN '2016-01-01' AND '2016-12-31'
      AND grade IN ('E', 'F', 'G')
)
SELECT grade, COUNT(*) AS loans, SUM(default_flag) AS defaults
FROM high_risk_loans
GROUP BY grade
ORDER BY grade;

-- 8. Approximate aggregation
SELECT APPROX_COUNT_DISTINCT(id) AS approx_unique
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`;
