-- Phase 9 — Train logistic regression model. See PRD §Phase 9.

CREATE OR REPLACE MODEL `de-zoomcamp-2025-12345.credit_risk.default_prediction_model`
OPTIONS (
    model_type        = 'logistic_reg',
    input_label_cols  = ['default_flag'],
    DATA_SPLIT_METHOD = 'AUTO_SPLIT',
    max_iterations    = 20,
    l1_reg            = 0.1,
    l2_reg            = 0.1
) AS
SELECT *
FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`
WHERE default_flag IS NOT NULL;

SELECT *
FROM ML.FEATURE_INFO(MODEL `de-zoomcamp-2025-12345.credit_risk.default_prediction_model`);
