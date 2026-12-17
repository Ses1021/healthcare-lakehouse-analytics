-- Databricks notebook source
# 08 - Healthcare Utilization Analytics

## Objective

Evaluate healthcare utilization patterns across
patient populations and encounter classifications.

## Key Performance Indicators

- Total healthcare encounters
- Inpatient admissions
- Emergency department visits
- Ambulatory visits
- Average inpatient length of stay
- Encounters per patient
- 30-day hospital readmission rate

## Business Purpose

Identify utilization patterns and support future
healthcare reporting and population health initiatives.


-- COMMAND ----------

/*Creating a patient-level utilization profile*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.analytics.patient_utilization_profile AS

SELECT
    patient_id,

    COUNT(*) AS total_encounters,

    COUNT_IF(encounter_type = 'inpatient')
        AS inpatient_admissions,

    COUNT_IF(encounter_type = 'emergency')
        AS emergency_visits,

    COUNT_IF(encounter_type = 'ambulatory')
        AS ambulatory_visits,

    COUNT_IF(encounter_type = 'outpatient')
        AS outpatient_visits,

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

GROUP BY patient_id;

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.analytics.patient_utilization_profile

ORDER BY total_encounters DESC

LIMIT 20;

-- COMMAND ----------

/*Combining clinical, patient, and utilization datasets*/

SELECT
    c.chronic_disease_group,

    COUNT(*) AS total_patients,

    SUM(COALESCE(u.total_encounters, 0))
        AS total_encounters,

    SUM(COALESCE(u.inpatient_admissions, 0))
        AS inpatient_admissions,

    SUM(COALESCE(u.emergency_visits, 0))
        AS emergency_visits,

    ROUND(
        AVG(COALESCE(u.total_encounters, 0)),
        2
    ) AS avg_encounters_per_patient,

    ROUND(
        AVG(COALESCE(u.inpatient_admissions, 0)),
        2
    ) AS avg_admissions_per_patient,

    ROUND(
        AVG(COALESCE(u.emergency_visits, 0)),
        2
    ) AS avg_ed_visits_per_patient

FROM healthcare_lakehouse.analytics.patient_chronic_profile c

LEFT JOIN
healthcare_lakehouse.analytics.patient_utilization_profile u

    ON c.patient_id = u.patient_id

GROUP BY c.chronic_disease_group

ORDER BY c.chronic_disease_group;

-- COMMAND ----------

/*Analyzing readmission rates by chronic disease burden
Reusing the validated Version 2 readmission algorithm*/

WITH discharge_profiles AS (

    SELECT
        r.encounter_id,
        r.patient_id,
        r.readmission_flag,

        COUNT(DISTINCT c.condition_group)
            AS chronic_condition_count

    FROM healthcare_lakehouse.analytics.readmissions_v2 r

    LEFT JOIN
    healthcare_lakehouse.analytics.chronic_disease_cohort c

        ON r.patient_id = c.patient_id

        AND c.first_recorded_diagnosis
            <= CAST(r.discharge_date AS DATE)

    WHERE r.eligible_discharge_flag = 1

    GROUP BY
        r.encounter_id,
        r.patient_id,
        r.readmission_flag

),

categorized AS (

    SELECT
        *,

        CASE
            WHEN chronic_condition_count = 0
                THEN '0 - No selected conditions'

            WHEN chronic_condition_count = 1
                THEN '1 - One condition'

            WHEN chronic_condition_count = 2
                THEN '2 - Two conditions'

            ELSE '3 - Three or more conditions'

        END AS chronic_disease_group

    FROM discharge_profiles

)

SELECT
    chronic_disease_group,

    COUNT(DISTINCT patient_id)
        AS unique_patients,

    COUNT(*) AS eligible_discharges,

    SUM(readmission_flag)
        AS readmissions,

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(COUNT(*), 0),
        2
    ) AS readmission_rate

FROM categorized

GROUP BY chronic_disease_group

ORDER BY chronic_disease_group;

-- COMMAND ----------

/*Creating a monthly healthcare utilization view*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.monthly_utilization_metrics AS

SELECT
    CAST(
        DATE_TRUNC('MONTH', admission_date)
        AS DATE
    ) AS reporting_month,

    COUNT(*) AS total_encounters,

    COUNT(DISTINCT patient_id)
        AS unique_patients,

    COUNT_IF(encounter_type = 'inpatient')
        AS inpatient_admissions,

    COUNT_IF(encounter_type = 'emergency')
        AS emergency_visits,

    COUNT_IF(encounter_type = 'ambulatory')
        AS ambulatory_visits,

    COUNT_IF(encounter_type = 'outpatient')
        AS outpatient_visits,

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

GROUP BY reporting_month;

-- COMMAND ----------

/*Creating the final monthly readmission reporting view*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.monthly_readmission_metrics AS

SELECT
    CAST(
        DATE_TRUNC('MONTH', discharge_date)
        AS DATE
    ) AS reporting_month,

    COUNT(*) AS total_discharges,

    SUM(eligible_discharge_flag)
        AS eligible_discharges,

    COUNT_IF(eligible_discharge_flag = 0)
        AS excluded_discharges,

    COALESCE(SUM(readmission_flag), 0)
        AS readmissions,

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(SUM(eligible_discharge_flag), 0),
        2
    ) AS readmission_rate,

    SUM(same_day_review_flag)
        AS same_day_review_count

FROM healthcare_lakehouse.analytics.readmissions_v2

GROUP BY reporting_month;

-- COMMAND ----------

/*Creating PopHealth reporting view*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.population_health_metrics AS

SELECT
    c.chronic_disease_group,

    COUNT(*) AS total_patients,

    SUM(COALESCE(u.total_encounters, 0))
        AS total_encounters,

    SUM(COALESCE(u.inpatient_admissions, 0))
        AS inpatient_admissions,

    SUM(COALESCE(u.emergency_visits, 0))
        AS emergency_visits,

    ROUND(
        AVG(COALESCE(u.total_encounters, 0)),
        2
    ) AS avg_encounters_per_patient,

    ROUND(
        AVG(COALESCE(u.inpatient_admissions, 0)),
        2
    ) AS avg_admissions_per_patient,

    ROUND(
        AVG(COALESCE(u.emergency_visits, 0)),
        2
    ) AS avg_ed_visits_per_patient

FROM healthcare_lakehouse.analytics.patient_chronic_profile c

LEFT JOIN
healthcare_lakehouse.analytics.patient_utilization_profile u

    ON c.patient_id = u.patient_id

GROUP BY c.chronic_disease_group;

-- COMMAND ----------

/*Using this query to retrieve the main results needed to validate the population health and utilization reporting datasets.*/ 

WITH patient_metrics AS (

    SELECT
        COUNT(DISTINCT id) AS total_patients

    FROM healthcare_lakehouse.patient.patients

    WHERE id IS NOT NULL AND TRIM(id) <> ''

),

chronic_metrics AS (

    SELECT
        COUNT(*) AS profiled_patients,

        COUNT_IF(chronic_condition_count >= 1)
            AS patients_with_chronic_conditions,

        COUNT_IF(chronic_condition_count >= 2)
            AS patients_with_multiple_conditions,

        COUNT_IF(chronic_condition_count >= 3)
            AS patients_with_three_plus_conditions

    FROM healthcare_lakehouse.analytics.patient_chronic_profile

),

utilization_metrics AS (

    SELECT
        SUM(total_encounters) AS total_encounters,

        SUM(inpatient_admissions)
            AS inpatient_admissions,

        SUM(emergency_visits)
            AS emergency_visits,

        SUM(ambulatory_visits)
            AS ambulatory_visits,

        SUM(outpatient_visits)
            AS outpatient_visits

    FROM healthcare_lakehouse.reporting.monthly_utilization_metrics

),

readmission_metrics AS (

    SELECT
        SUM(total_discharges)
            AS total_inpatient_discharges,

        SUM(eligible_discharges)
            AS eligible_discharges,

        SUM(excluded_discharges)
            AS excluded_discharges,

        SUM(readmissions)
            AS total_readmissions,

        ROUND(
            100.0 * SUM(readmissions)
            / NULLIF(SUM(eligible_discharges), 0),
            2
        ) AS readmission_rate

    FROM healthcare_lakehouse.reporting.monthly_readmission_metrics

),

population_reporting AS (

    SELECT
        SUM(total_patients) AS reported_patients,

        SUM(total_encounters) AS reported_encounters

    FROM healthcare_lakehouse.reporting.population_health_metrics

)

SELECT
    p.*,
    c.*,

    ROUND(
        100.0 * c.patients_with_chronic_conditions
        / NULLIF(p.total_patients, 0),
        2
    ) AS chronic_disease_prevalence,

    u.*,
    r.*,
    pr.*,

    p.total_patients - c.profiled_patients
        AS patient_profile_discrepancy,

    p.total_patients - pr.reported_patients
        AS patient_reporting_discrepancy,

    u.total_encounters - pr.reported_encounters
        AS encounter_reporting_discrepancy

FROM patient_metrics p
CROSS JOIN chronic_metrics c
CROSS JOIN utilization_metrics u
CROSS JOIN readmission_metrics r
CROSS JOIN population_reporting pr;

-- COMMAND ----------

Key findings
- 29.58% of the patient population has at least one selected recorded chronic condition.
- 4.64% of the total population has multiple selected chronic conditions.
- 15.70% of patients with selected chronic conditions have multiple conditions.
- 20 patients have three or more selected chronic conditions, representing a potential cohort for further utilization analysis.

-- COMMAND ----------

Population Health and Reporting Validation Summary

Summary

Population health and healthcare utilization reporting datasets were developed within a Databricks healthcare lakehouse containing 1,163 synthetic patients and 61,459 healthcare encounters.

Population Health Findings

- Identified 344 patients with at least one selected chronic condition.
- Calculated a recorded chronic disease prevalence of 29.58%.
- Identified 54 patients with multiple selected chronic conditions.
- Identified 20 patients with three or more selected chronic conditions.
- Identified 291 patients with recorded prediabetes without a matching recorded type 2 diabetes diagnosis.

Healthcare Utilization Findings

- 61,459 total healthcare encounters.
- 1,728 inpatient admissions.
- 2,168 emergency department encounters.
- 20,124 ambulatory encounters.
- 10,837 outpatient encounters.
- 26,602 encounters across other encounter classifications.
- 52.85 average historical encounters per patient.

Readmission Reporting Findings

The refined Version 2 readmission algorithm identified 452 qualifying readmissions across 1,720 eligible inpatient discharges, resulting in a readmission rate of 26.28%.

## Reporting Validation

Patient profiles, population health reporting datasets, and healthcare utilization reporting datasets were reconciled against their underlying data sources.

All three aggregate reconciliation checks returned zero discrepancies. Monthly readmission reporting also reproduced the refined algorithm's overall results.
