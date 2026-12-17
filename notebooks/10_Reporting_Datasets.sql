-- Databricks notebook source
/*Creating an executive KPI reporting view*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.executive_kpis AS

WITH patient_metrics AS (

    SELECT
        COUNT(DISTINCT id) AS total_patients

    FROM healthcare_lakehouse.patient.patients

    WHERE id IS NOT NULL AND TRIM(id) <> ''

),

utilization_metrics AS (

    SELECT
        COUNT(*) AS total_encounters,

        COUNT_IF(encounter_type = 'inpatient')
            AS inpatient_admissions,

        COUNT_IF(encounter_type = 'emergency')
            AS emergency_visits,

        ROUND(
            AVG(
                CASE
                    WHEN encounter_type = 'inpatient'
                    THEN TIMESTAMPDIFF(
                        SECOND,
                        admission_date,
                        discharge_date
                    ) / 86400.0
                END
            ), 2
        ) AS avg_inpatient_los_days

    FROM healthcare_lakehouse.analytics.validated_encounters

),

readmission_metrics AS (

    SELECT
        SUM(eligible_discharge_flag)
            AS eligible_discharges,

        SUM(readmission_flag)
            AS total_readmissions,

        ROUND(
            100.0 * SUM(readmission_flag)
            / NULLIF(SUM(eligible_discharge_flag), 0),
            2
        ) AS readmission_rate

    FROM healthcare_lakehouse.analytics.readmissions_v2

),

chronic_metrics AS (

    SELECT
        COUNT_IF(chronic_condition_count >= 1)
            AS chronic_disease_patients,

        COUNT_IF(chronic_condition_count >= 2)
            AS multimorbidity_patients

    FROM healthcare_lakehouse.analytics.patient_chronic_profile

),

quality_metrics AS (

    SELECT
        ROUND(
            100.0 * COUNT_IF(status = 'PASS')
            / NULLIF(COUNT(*), 0),
            2
        ) AS data_quality_pass_rate

    FROM healthcare_lakehouse.reporting.data_quality_scorecard

)

SELECT
    p.*,
    u.*,
    r.*,
    c.*,
    q.*,

    ROUND(
        100.0 * c.chronic_disease_patients
        / NULLIF(p.total_patients, 0),
        2
    ) AS chronic_disease_prevalence

FROM patient_metrics p
CROSS JOIN utilization_metrics u
CROSS JOIN readmission_metrics r
CROSS JOIN chronic_metrics c
CROSS JOIN quality_metrics q;

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.reporting.executive_kpis;

-- COMMAND ----------

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.prediabetes_population_metrics AS

WITH prediabetes AS (

    SELECT DISTINCT
        c.patient AS patient_id

    FROM healthcare_lakehouse.clinical.conditions c

    WHERE CAST(c.code AS STRING) = '15777000'

    AND EXISTS (
        SELECT 1
        FROM healthcare_lakehouse.patient.patients p
        WHERE p.id = c.patient
    )

),

diabetes AS (

    SELECT DISTINCT patient_id

    FROM healthcare_lakehouse.analytics.chronic_disease_cohort

    WHERE condition_group = 'Type 2 Diabetes'

)

SELECT
    COUNT(*) AS total_prediabetes_patients,

    COUNT_IF(d.patient_id IS NOT NULL)
        AS patients_with_recorded_diabetes,

    COUNT_IF(d.patient_id IS NULL)
        AS prediabetes_without_recorded_diabetes,

    ROUND(
        100.0 * COUNT_IF(d.patient_id IS NOT NULL)
        / NULLIF(COUNT(*), 0),
        2
    ) AS diagnosis_overlap_percentage,

    ROUND(
        100.0 * COUNT_IF(d.patient_id IS NULL)
        / NULLIF(COUNT(*), 0),
        2
    ) AS no_recorded_diabetes_percentage

FROM prediabetes p

LEFT JOIN diabetes d

    ON p.patient_id = d.patient_id;

-- COMMAND ----------

/*Creating a chronic disease prevalence reporting view*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.chronic_disease_prevalence AS

WITH population AS (

    SELECT COUNT(DISTINCT id) AS total_patients

    FROM healthcare_lakehouse.patient.patients

    WHERE id IS NOT NULL AND TRIM(id) <> ''

),

condition_groups AS (

    SELECT DISTINCT condition_group

    FROM healthcare_lakehouse.clinical.chronic_condition_reference

),

condition_counts AS (

    SELECT
        condition_group,
        COUNT(DISTINCT patient_id) AS diagnosed_patients

    FROM healthcare_lakehouse.analytics.chronic_disease_cohort

    GROUP BY condition_group

)

SELECT
    g.condition_group,

    COALESCE(c.diagnosed_patients, 0)
        AS diagnosed_patients,

    p.total_patients,

    ROUND(
        100.0 * COALESCE(c.diagnosed_patients, 0)
        / NULLIF(p.total_patients, 0),
        2
    ) AS recorded_prevalence_pct

FROM condition_groups g

LEFT JOIN condition_counts c
    ON g.condition_group = c.condition_group

CROSS JOIN population p;

-- COMMAND ----------

/*Verifying reporting schema*/

SHOW TABLES IN healthcare_lakehouse.reporting;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.executive_kpis;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.chronic_disease_prevalence;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.monthly_utilization_metrics
ORDER BY reporting_month;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.monthly_readmission_metrics
ORDER BY reporting_month;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.population_health_metrics;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.prediabetes_population_metrics;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.data_quality_scorecard;

-- COMMAND ----------

SELECT * FROM healthcare_lakehouse.reporting.readmission_algorithm_performance;

-- COMMAND ----------

SELECT
    encounter_type,
    COUNT(*) AS total_encounters
FROM healthcare_lakehouse.analytics.validated_encounters
GROUP BY encounter_type
ORDER BY total_encounters DESC;

-- COMMAND ----------

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.encounter_type_metrics AS

SELECT
    encounter_type,

    COUNT(*) AS total_encounters,

    COUNT(DISTINCT patient_id) AS unique_patients,

    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage_of_encounters

FROM healthcare_lakehouse.analytics.validated_encounters

GROUP BY encounter_type;

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.reporting.encounter_type_metrics
ORDER BY total_encounters DESC;