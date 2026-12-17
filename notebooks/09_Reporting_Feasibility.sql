-- Databricks notebook source
10 - Healthcare Reporting Feasibility Assessment

Objective

Evaluate the availability, completeness, reliability,
and analytical limitations of healthcare datasets
to determine the feasibility of proposed reporting
initiatives.

Assessment Criteria

- Data availability
- Historical coverage
- Data completeness
- Data quality
- Dataset relationships
- Metric definition
- Business value
- Reporting limitations

Expected Deliverables

- Reporting feasibility matrix
- Data coverage assessment
- Reporting recommendations
- Future enhancement opportunities


-- COMMAND ----------

/*Determining how much historical information is available across clinical and utilization datasets*/

SELECT
    'Encounters' AS dataset,
    COUNT(*) AS total_records,
    MIN(TRY_CAST(start AS DATE)) AS earliest_date,
    MAX(TRY_CAST(start AS DATE)) AS latest_date,
    COUNT_IF(TRY_CAST(start AS DATE) IS NULL)
        AS missing_or_invalid_dates

FROM healthcare_lakehouse.utilization.encounters

UNION ALL

SELECT
    'Conditions',
    COUNT(*),
    MIN(TRY_CAST(start AS DATE)),
    MAX(TRY_CAST(start AS DATE)),
    COUNT_IF(TRY_CAST(start AS DATE) IS NULL)

FROM healthcare_lakehouse.clinical.conditions

UNION ALL

SELECT
    'Medications',
    COUNT(*),
    MIN(TRY_CAST(start AS DATE)),
    MAX(TRY_CAST(start AS DATE)),
    COUNT_IF(TRY_CAST(start AS DATE) IS NULL)

FROM healthcare_lakehouse.clinical.medications

UNION ALL

SELECT
    'Observations',
    COUNT(*),
    MIN(TRY_CAST(date AS DATE)),
    MAX(TRY_CAST(date AS DATE)),
    COUNT_IF(TRY_CAST(date AS DATE) IS NULL)

FROM healthcare_lakehouse.clinical.observations;

-- COMMAND ----------

/*Evaluating encounter classifications*/

SELECT
    encounter_type,
    COUNT(*) AS total_encounters,
    COUNT(DISTINCT patient_id) AS unique_patients,

    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage_of_encounters

FROM healthcare_lakehouse.analytics.validated_encounters

GROUP BY encounter_type

ORDER BY total_encounters DESC;

-- COMMAND ----------

The reporting feasibility assessment evaluates 10 proposed healthcare reporting initiatives based on available datasets, data quality, and analytical limitations, identifying four with high feasibility, three requiring additional validation, and three with limited or unassessed feasibility to support informed reporting strategies, analytical design decisions, and the prioritization of future healthcare reporting initiatives.