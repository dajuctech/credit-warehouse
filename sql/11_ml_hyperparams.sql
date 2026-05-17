-- Phase 12 — Hyperparameter tuning. See PRD §Phase 12.

CREATE OR REPLACE MODEL `de-zoomcamp-2025-12345.credit_risk.default_model_tuned`
OPTIONS (
    model_type          = 'logistic_reg',
    input_label_cols    = ['default_flag'],
    DATA_SPLIT_METHOD   = 'AUTO_SPLIT',
    num_trials          = 6,
    max_parallel_trials = 2,
    l1_reg              = hparam_range(0, 1),
    l2_reg              = hparam_candidates([0, 0.1, 1, 10])
) AS
SELECT *
FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`
WHERE default_flag IS NOT NULL;

-- Inspect each of the 6 trials and which hyperparameters won
SELECT
    trial_id,
    hyperparameters.l1_reg AS l1_reg,
    hyperparameters.l2_reg AS l2_reg,
    hparam_tuning_evaluation_metrics.roc_auc AS trial_auc,
    is_optimal
FROM ML.TRIAL_INFO(MODEL `de-zoomcamp-2025-12345.credit_risk.default_model_tuned`)
ORDER BY trial_auc DESC;

-- Compare tuned vs default. Tuned model needs explicit eval data.
SELECT 'default_model' AS model_name, roc_auc, precision, recall, f1_score
FROM ML.EVALUATE(
    MODEL `de-zoomcamp-2025-12345.credit_risk.default_prediction_model`,
    (SELECT * FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`
     WHERE default_flag IS NOT NULL)
)
UNION ALL
SELECT 'tuned_model' AS model_name, roc_auc, precision, recall, f1_score
FROM ML.EVALUATE(
    MODEL `de-zoomcamp-2025-12345.credit_risk.default_model_tuned`,
    (SELECT * FROM `de-zoomcamp-2025-12345.credit_risk.loans_ml_features`
     WHERE default_flag IS NOT NULL)
);
