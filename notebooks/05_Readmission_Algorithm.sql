-- Databricks notebook source
# 05 - Hospital Readmission Algorithm

## Business Objective

Develop a reusable healthcare algorithm to identify
30-day inpatient hospital readmissions and support
population health reporting.

## Measure Definition

An inpatient discharge followed by another inpatient
admission within 30 days.

## Numerator

Eligible inpatient discharges followed by a qualifying
inpatient admission within 30 days.

## Denominator

Eligible inpatient discharges with sufficient follow-up.

## Development Strategy

Version 1: Baseline algorithm
Version 2: Refined algorithm
Version 3: Validated reporting algorithm

## Limitations

This is an educational healthcare measure using
synthetic data and is not an official CMS measure.


-- COMMAND ----------

/*Verifying if the data supports the use case*/

SELECT
    COUNT(*) AS total_inpatient_encounters,

    COUNT(DISTINCT patient_id)
        AS unique_inpatient_patients,

    MIN(admission_date)
        AS earliest_admission,

    MAX(discharge_date)
        AS latest_discharge

FROM healthcare_lakehouse.analytics.validated_encounters

WHERE encounter_type = 'inpatient';

-- COMMAND ----------

/*Determining how many patients have multiple inpatient admissions*/

WITH patient_admissions AS (

    SELECT
        patient_id,
        COUNT(*) AS inpatient_admissions

    FROM healthcare_lakehouse.analytics.validated_encounters

    WHERE encounter_type = 'inpatient'

    GROUP BY patient_id

)

SELECT
    COUNT(*) AS total_inpatient_patients,

    COUNT_IF(inpatient_admissions >= 2)
        AS patients_with_multiple_admissions,

    COUNT_IF(inpatient_admissions >= 3)
        AS patients_with_three_or_more_admissions,

    MAX(inpatient_admissions)
        AS maximum_patient_admissions

FROM patient_admissions;

-- COMMAND ----------

/*Using LEAD() window function to access the next inpatient admission for each patient*/

CREATE OR REPLACE TABLE
healthcare_lakehouse.analytics.readmissions_v1

USING DELTA AS

WITH inpatient_encounters AS (

    SELECT
        encounter_id,
        patient_id,
        organization_id,
        admission_date,
        discharge_date

    FROM healthcare_lakehouse.analytics.validated_encounters

    WHERE encounter_type = 'inpatient'

),

next_encounters AS (

    SELECT
        *,

        LEAD(encounter_id) OVER (
            PARTITION BY patient_id
            ORDER BY admission_date, encounter_id
        ) AS next_encounter_id,

        LEAD(admission_date) OVER (
            PARTITION BY patient_id
            ORDER BY admission_date, encounter_id
        ) AS next_admission_date

    FROM inpatient_encounters

)

SELECT
    *,

    ROUND(
        TIMESTAMPDIFF(
            SECOND,
            discharge_date,
            next_admission_date
        ) / 86400.0, 2
    ) AS days_to_readmission,

    CASE

        WHEN next_admission_date >= discharge_date

        AND next_admission_date <=
            discharge_date + INTERVAL 30 DAYS

        THEN 1

        ELSE 0

    END AS readmission_flag

FROM next_encounters;

-- COMMAND ----------

/*Calculating the baseline readmission rate*/

SELECT
    COUNT(*) AS total_inpatient_discharges,

    SUM(readmission_flag)
        AS total_readmissions,

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(COUNT(*), 0), 2
    ) AS baseline_readmission_rate

FROM healthcare_lakehouse.analytics.readmissions_v1;

-- COMMAND ----------

/*Analyzing historical readmission trends*/

SELECT
    DATE_TRUNC('MONTH', discharge_date)
        AS reporting_month,

    COUNT(*) AS total_discharges,

    SUM(readmission_flag)
        AS readmissions,

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(COUNT(*), 0), 2
    ) AS readmission_rate

FROM healthcare_lakehouse.analytics.readmissions_v1

GROUP BY reporting_month

ORDER BY reporting_month;

-- COMMAND ----------

/*Identifying if there are any overlapping inpatient encounters*/

SELECT
    encounter_id,
    patient_id,
    admission_date,
    discharge_date,
    next_admission_date,
    days_to_readmission

FROM healthcare_lakehouse.analytics.readmissions_v1

WHERE next_admission_date < discharge_date

ORDER BY patient_id, admission_date;

-- COMMAND ----------

/*Identifying insufficient follow-up periods*/

WITH data_coverage AS (

    SELECT
        MAX(discharge_date) AS latest_observed_date

    FROM healthcare_lakehouse.analytics.validated_encounters

)

SELECT
    COUNT(*) AS potentially_incomplete_discharges

FROM healthcare_lakehouse.analytics.readmissions_v1 r

CROSS JOIN data_coverage d

WHERE r.discharge_date + INTERVAL 30 DAYS
    > d.latest_observed_date;

-- COMMAND ----------

/*Identifying same-day readmissions*/

SELECT
    COUNT(*) AS same_day_readmissions

FROM healthcare_lakehouse.analytics.readmissions_v1

WHERE readmission_flag = 1

AND CAST(next_admission_date AS DATE)
    = CAST(discharge_date AS DATE);

-- COMMAND ----------

WITH source_data AS (

    SELECT
        COUNT(*) AS original_encounter_count
    FROM healthcare_lakehouse.utilization.encounters

),

validated_data AS (

    SELECT
        COUNT(*) AS validated_encounter_count
    FROM healthcare_lakehouse.analytics.validated_encounters

),

data_coverage AS (

    SELECT
        MAX(discharge_date) AS latest_observed_date
    FROM healthcare_lakehouse.analytics.validated_encounters

),

readmission_metrics AS (

    SELECT
        COUNT(*) AS total_inpatient_discharges,

        COALESCE(SUM(readmission_flag), 0)
            AS total_flagged_readmissions,

        ROUND(
            100.0 * SUM(readmission_flag)
            / NULLIF(COUNT(*), 0), 2
        ) AS baseline_readmission_rate,

        COUNT_IF(
            next_admission_date < discharge_date
        ) AS overlapping_encounter_count,

        COUNT_IF(
            discharge_date + INTERVAL 30 DAYS
            > latest_observed_date
        ) AS incomplete_followup_count,

        COUNT_IF(
            readmission_flag = 1
            AND CAST(next_admission_date AS DATE)
                = CAST(discharge_date AS DATE)
        ) AS same_day_readmission_count

    FROM healthcare_lakehouse.analytics.readmissions_v1

    CROSS JOIN data_coverage

),

quality_metrics AS (

    SELECT
        ROUND(
            100.0 * COUNT_IF(status = 'PASS')
            / NULLIF(COUNT(*), 0), 2
        ) AS overall_quality_pass_rate

    FROM healthcare_lakehouse.reporting.data_quality_scorecard

)

SELECT
    s.original_encounter_count,
    v.validated_encounter_count,
    r.total_inpatient_discharges,
    r.total_flagged_readmissions,
    r.baseline_readmission_rate,
    r.overlapping_encounter_count,
    r.incomplete_followup_count,
    r.same_day_readmission_count,
    q.overall_quality_pass_rate

FROM source_data s
CROSS JOIN validated_data v
CROSS JOIN readmission_metrics r
CROSS JOIN quality_metrics q;

-- COMMAND ----------

Findings:
Despite achieving 100% encounter retention and a 100% data quality check pass rate, the analysis identified 118 overlapping encounters, 102 same-day readmissions (22.72% of flagged readmissions), and eight incomplete follow-up periods, highlighting potential limitations in the LEAD() algorithm and demonstrating that the baseline readmission rate of 25.98% requires further validation, as structural data quality does not necessarily guarantee clinical accuracy or correct analytical business logic.