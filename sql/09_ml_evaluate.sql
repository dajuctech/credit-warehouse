-- Phase 10 — Evaluate. See PRD §Phase 10.

SELECT *
FROM ML.EVALUATE(
    MODEL `de-zoomcamp-2025-12345.credit_risk.default_prediction_model`,
    (
        SELECT *
        FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`
        WHERE default_flag IS NOT NULL
    )
);
