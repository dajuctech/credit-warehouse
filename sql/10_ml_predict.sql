-- Phase 11 — ML.PREDICT and ML.EXPLAIN_PREDICT. See PRD §Phase 11.

SELECT *
FROM ML.PREDICT(
    MODEL `de-zoomcamp-2025-12345.credit_risk.default_prediction_model`,
    (
        SELECT *
        FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`
        WHERE default_flag IS NOT NULL
    )
)
LIMIT 50;

SELECT *
FROM ML.EXPLAIN_PREDICT(
    MODEL `de-zoomcamp-2025-12345.credit_risk.default_prediction_model`,
    (
        SELECT *
        FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`
        WHERE default_flag IS NOT NULL
    ),
    STRUCT(3 AS top_k_features)
)
LIMIT 50;

-- Predicted vs actual default rates by grade
SELECT
    grade,
    COUNT(*)                                                AS total_loans,
    SUM(predicted_default_flag)                             AS predicted_defaults,
    SUM(default_flag)                                       AS actual_defaults,
    ROUND(100.0 * SUM(predicted_default_flag)/COUNT(*), 2)  AS predicted_default_rate_pct,
    ROUND(100.0 * SUM(default_flag)/COUNT(*), 2)            AS actual_default_rate_pct
FROM ML.PREDICT(
    MODEL `de-zoomcamp-2025-12345.credit_risk.default_prediction_model`,
    (SELECT * FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`)
)
GROUP BY grade
ORDER BY grade;
