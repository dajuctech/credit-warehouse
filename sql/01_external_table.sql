-- Phase 2 — External table over GCS files. See PRD §Phase 2.

CREATE SCHEMA IF NOT EXISTS `de-zoomcamp-2025-12345.credit_risk`
OPTIONS (location = 'europe-west2');

CREATE OR REPLACE EXTERNAL TABLE `de-zoomcamp-2025-12345.credit_risk.external_loan_data`
OPTIONS (
    format            = 'CSV',
    skip_leading_rows = 1,
    uris              = ['gs://de-zoomcamp-2025-12345-credit-data-lake/lending-club/*']
);

SELECT
    id,
    issue_d,
    loan_amnt,
    grade,
    loan_status,
    default_flag
FROM `de-zoomcamp-2025-12345.credit_risk.external_loan_data`
LIMIT 10;
