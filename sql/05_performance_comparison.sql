-- Phase 5 — Three-way performance comparison.
-- Run each query and note the "bytes processed" estimate shown in the BigQuery UI.
--
-- KEY LESSON: bytes scanned depends on WHICH COLUMNS the query reads, not how
-- many rows. A 2-column query is ~7 MB across the whole table either way, and
-- there's nothing left to prune below that. To see partitioning/clustering work,
-- we need (a) more columns so there's data to skip, and (b) a narrow date
-- filter so partitions can actually be eliminated.

------------------------------------------------------------
-- PART A — The naive comparison (shows NO difference, deliberately)
-- All three scan ~7 MB because only `issue_date` + `grade` are read.
------------------------------------------------------------

SELECT COUNT(*) AS loans
FROM `de-zoomcamp-2025-12345.credit_risk.loans_non_partitioned`
WHERE issue_date BETWEEN '2015-01-01' AND '2016-12-31'
  AND grade = 'B';

SELECT COUNT(*) AS loans
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned`
WHERE issue_date BETWEEN '2015-01-01' AND '2016-12-31'
  AND grade = 'B';

SELECT COUNT(*) AS loans
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`
WHERE issue_date BETWEEN '2015-01-01' AND '2016-12-31'
  AND grade = 'B';

------------------------------------------------------------
-- PART B — The proper comparison (multiple columns, narrow date)
-- Now Q1 stays high, Q2 drops sharply (date pruning),
-- Q3 drops further (grade-block pruning within the month).
------------------------------------------------------------

-- Q1: non-partitioned — scans every row of 4 columns
SELECT COUNT(*) AS loans, AVG(int_rate) AS avg_rate, AVG(loan_amnt) AS avg_amnt
FROM `de-zoomcamp-2025-12345.credit_risk.loans_non_partitioned`
WHERE issue_date BETWEEN '2016-06-01' AND '2016-06-30'
  AND grade = 'B';

-- Q2: partitioned — only the 2016-06 partition is read
SELECT COUNT(*) AS loans, AVG(int_rate) AS avg_rate, AVG(loan_amnt) AS avg_amnt
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned`
WHERE issue_date BETWEEN '2016-06-01' AND '2016-06-30'
  AND grade = 'B';

-- Q3: partitioned + clustered — within 2016-06, only grade-B blocks read
SELECT COUNT(*) AS loans, AVG(int_rate) AS avg_rate, AVG(loan_amnt) AS avg_amnt
FROM `de-zoomcamp-2025-12345.credit_risk.loans_partitioned_clustered`
WHERE issue_date BETWEEN '2016-06-01' AND '2016-06-30'
  AND grade = 'B';
