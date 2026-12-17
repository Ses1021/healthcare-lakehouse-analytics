-- Databricks notebook source
# 07 - Population Health Analytics

## Objective

Analyze patient demographics, chronic disease burden,
comorbidities, and healthcare utilization to support
population health reporting initiatives.

## Business Questions

- What are the most prevalent chronic conditions?
- Which patient populations have multiple chronic conditions?
- Which chronic conditions are associated with higher utilization?
- Which patient populations have higher readmission rates?
- What reporting initiatives are feasible with available data?

## Deliverables

- Chronic disease population analysis
- Patient-level analytical dataset
- Comorbidity analysis
- Healthcare utilization analysis
- Population health reporting datasets
- Reporting recommendations


-- COMMAND ----------

/*Identifying the chronic disease cohorts*/

SELECT
    code,
    description,
    COUNT(*) AS total_diagnoses,
    COUNT(DISTINCT patient) AS unique_patients

FROM healthcare_lakehouse.clinical.conditions

WHERE LOWER(description) LIKE '%diabetes%'
   OR LOWER(description) LIKE '%hypertension%'
   OR LOWER(description) LIKE '%kidney disease%'
   OR LOWER(description) LIKE '%asthma%'
   OR LOWER(description) LIKE '%obstructive pulmonary%'

GROUP BY code, description

ORDER BY unique_patients DESC;

-- COMMAND ----------

/*Creating a reusable referance table*/

CREATE OR REPLACE TABLE
healthcare_lakehouse.clinical.chronic_condition_reference

USING DELTA AS

SELECT *

FROM VALUES

    -- Type 2 Diabetes
    ('44054006', 'Type 2 Diabetes'),
    ('368581000119106', 'Type 2 Diabetes'),
    ('422034002', 'Type 2 Diabetes'),
    ('1551000119108', 'Type 2 Diabetes'),
    ('97331000119101', 'Type 2 Diabetes'),
    ('90781000119102', 'Type 2 Diabetes'),
    ('1501000119109', 'Type 2 Diabetes'),

    -- Hypertension
    ('59621000', 'Hypertension'),

    -- Chronic Kidney Disease
    ('709044004', 'Chronic Kidney Disease'),
    ('431855005', 'Chronic Kidney Disease'),
    ('431856006', 'Chronic Kidney Disease'),

    -- Asthma
    ('195967001', 'Asthma'),
    ('233678006', 'Asthma'),

    -- COPD
    ('13645005', 'COPD')

AS t(
    condition_code,
    condition_group
);

-- COMMAND ----------

/*Validating referance table*/

SELECT
    r.condition_group,
    r.condition_code,
    COUNT(c.code) AS diagnosis_records,
    COUNT(DISTINCT c.patient) AS unique_patients

FROM healthcare_lakehouse.clinical.chronic_condition_reference r

LEFT JOIN healthcare_lakehouse.clinical.conditions c

    ON r.condition_code = CAST(c.code AS STRING)

GROUP BY
    r.condition_group,
    r.condition_code

ORDER BY
    r.condition_group,
    unique_patients DESC;

-- COMMAND ----------

/*Creating cohort*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.analytics.chronic_disease_cohort AS

SELECT
    c.patient AS patient_id,
    r.condition_group,

    MIN(TRY_CAST(c.start AS DATE))
        AS first_recorded_diagnosis,

    COUNT(*) AS diagnosis_record_count

FROM healthcare_lakehouse.clinical.conditions c

INNER JOIN
healthcare_lakehouse.clinical.chronic_condition_reference r

    ON CAST(c.code AS STRING) = r.condition_code

WHERE TRY_CAST(c.start AS DATE) IS NOT NULL

AND EXISTS (

    SELECT 1

    FROM healthcare_lakehouse.patient.patients p

    WHERE p.id = c.patient

)

GROUP BY
    c.patient,
    r.condition_group;

-- COMMAND ----------

/*Determining the actual disease group populations*/

SELECT
    r.condition_group,

    COUNT(DISTINCT c.patient_id)
        AS unique_patients

FROM (
    SELECT DISTINCT condition_group

    FROM healthcare_lakehouse.clinical.chronic_condition_reference
) r

LEFT JOIN healthcare_lakehouse.analytics.chronic_disease_cohort c

    ON r.condition_group = c.condition_group

GROUP BY r.condition_group

ORDER BY unique_patients DESC;

-- COMMAND ----------

Faux Request ID: HC-002

Requester: Population Health Team (simulated)

Business question: How many patients have recorded prediabetes without a recorded type 2 diabetes diagnosis in the available history?

-- COMMAND ----------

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
    ) AS diagnosis_overlap_percentage

FROM prediabetes p

LEFT JOIN diabetes d

    ON p.patient_id = d.patient_id;

-- COMMAND ----------

Key analytical findings
- Potential preventive care cohort: 291 patients have recorded prediabetes without a matching type 2 diabetes diagnosis.
- Diagnosis overlap: 14.66% of patients with recorded prediabetes also have recorded type 2 diabetes.
- Data reconciliation: Both patient segments account for the entire identified prediabetes population.
- Future reporting opportunity: Historical diagnosis dates could support a longitudinal analysis of progression from prediabetes to type 2 diabetes.

-- COMMAND ----------

## Chronic Disease Reporting Definition

Initial exploration of the clinical conditions dataset identified additional diagnosis codes associated with type 2 diabetes, chronic kidney disease, and asthma that were not included in the original reporting reference table.

The chronic condition reference table was expanded from five to fourteen diagnosis codes to improve cohort identification and reporting coverage.

Related diabetic complications, stage-specific kidney disease diagnoses, and childhood asthma were incorporated into their respective disease groups. Prediabetes was retained as a separate analytical use case to avoid misclassification.

Patient-level deduplication was implemented to prevent multiple diagnosis codes from inflating disease prevalence metrics.

The expanded reference table represents a preliminary, dataset-specific reporting definition and requires clinical terminology validation before production use.

-- COMMAND ----------

/* Calculating recorded chronic disease prevalance*/

WITH population AS (

    SELECT
        COUNT(DISTINCT id) AS total_patients

    FROM healthcare_lakehouse.patient.patients

),

condition_counts AS (

    SELECT
        condition_group,

        COUNT(DISTINCT patient_id)
            AS diagnosed_patients

    FROM healthcare_lakehouse.analytics.chronic_disease_cohort

    GROUP BY condition_group

)

SELECT
    c.condition_group,
    c.diagnosed_patients,
    p.total_patients,

    ROUND(
        100.0 * c.diagnosed_patients
        / NULLIF(p.total_patients, 0),
        2
    ) AS recorded_prevalence_pct

FROM condition_counts c

CROSS JOIN population p

ORDER BY recorded_prevalence_pct DESC;

-- COMMAND ----------

/*Creating a patient-level chronic disease profile*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.analytics.patient_chronic_profile AS

WITH patient_population AS (

    SELECT DISTINCT
        id AS patient_id

    FROM healthcare_lakehouse.patient.patients

    WHERE id IS NOT NULL
        AND TRIM(id) <> ''

),

chronic_counts AS (

    SELECT
        patient_id,

        COUNT(DISTINCT condition_group)
            AS chronic_condition_count

    FROM healthcare_lakehouse.analytics.chronic_disease_cohort

    GROUP BY patient_id

)

SELECT
    p.patient_id,

    COALESCE(c.chronic_condition_count, 0)
        AS chronic_condition_count,

    CASE
        WHEN COALESCE(c.chronic_condition_count, 0) = 0
            THEN '0 - No selected conditions'

        WHEN c.chronic_condition_count = 1
            THEN '1 - One condition'

        WHEN c.chronic_condition_count = 2
            THEN '2 - Two conditions'

        ELSE '3 - Three or more conditions'

    END AS chronic_disease_group

FROM patient_population p

LEFT JOIN chronic_counts c

    ON p.patient_id = c.patient_id;

-- COMMAND ----------

/*Analyzing patient pop by disease*/

SELECT
    chronic_disease_group,

    COUNT(*) AS patient_count,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS population_percentage

FROM healthcare_lakehouse.analytics.patient_chronic_profile

GROUP BY chronic_disease_group

ORDER BY chronic_disease_group;

-- COMMAND ----------

/*Identifying common disease combinations*/

SELECT
    a.condition_group AS condition_one,
    b.condition_group AS condition_two,

    COUNT(DISTINCT a.patient_id)
        AS patients_with_both

FROM healthcare_lakehouse.analytics.chronic_disease_cohort a

INNER JOIN
healthcare_lakehouse.analytics.chronic_disease_cohort b

    ON a.patient_id = b.patient_id

    AND a.condition_group < b.condition_group

GROUP BY
    a.condition_group,
    b.condition_group

ORDER BY patients_with_both DESC;