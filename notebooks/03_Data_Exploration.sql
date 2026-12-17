-- Databricks notebook source
# 03 - Healthcare Data Exploration

## Objective

Explore healthcare datasets to understand their structure,
relationships, completeness, and analytical capabilities.

## Business Questions

1. What patient population is represented?
2. What types of healthcare encounters are available?
3. What historical reporting periods are supported?
4. What clinical conditions are most frequently recorded?
5. How are healthcare organizations represented?

## Expected Outcome

Establish an understanding of available healthcare data
to support ad-hoc requests, reporting feasibility,
population health analytics, and algorithm development.


-- COMMAND ----------

DESCRIBE TABLE healthcare_lakehouse.patient.patients;

-- COMMAND ----------

DESCRIBE TABLE healthcare_lakehouse.utilization.encounters;

-- COMMAND ----------

DESCRIBE TABLE healthcare_lakehouse.clinical.conditions;

-- COMMAND ----------

DESCRIBE TABLE healthcare_lakehouse.utilization.organizations;

-- COMMAND ----------

/*What patient population is represented in our healthcare lakehouse?*/
SELECT
    gender,
    COUNT(DISTINCT id) AS total_patients
FROM healthcare_lakehouse.patient.patients
GROUP BY gender
ORDER BY total_patients DESC;


-- COMMAND ----------

/*Analyzing the racial demographics*/
SELECT
    race,
    COUNT(DISTINCT id) AS total_patients
FROM healthcare_lakehouse.patient.patients
GROUP BY race
ORDER BY total_patients DESC;

-- COMMAND ----------

/*Using a CASE statement and date calculations to categorize patients*/
WITH patient_ages AS (

    SELECT
        id,
        FLOOR(
            MONTHS_BETWEEN(
                CURRENT_DATE(),
                TRY_CAST(birthdate AS DATE)
            ) / 12
        ) AS age

    FROM healthcare_lakehouse.patient.patients

    WHERE TRY_CAST(birthdate AS DATE) IS NOT NULL
      AND TRY_CAST(birthdate AS DATE) <= CURRENT_DATE()
      AND deathdate IS NULL

)

SELECT
    CASE
        WHEN age < 18 THEN '01 - Under 18'
        WHEN age BETWEEN 18 AND 34 THEN '02 - 18 to 34'
        WHEN age BETWEEN 35 AND 49 THEN '03 - 35 to 49'
        WHEN age BETWEEN 50 AND 64 THEN '04 - 50 to 64'
        ELSE '05 - 65 and Older'
    END AS age_group,

    COUNT(DISTINCT id) AS patient_count

FROM patient_ages

GROUP BY age_group
ORDER BY age_group;

-- COMMAND ----------

/*What types of healthcare services are represented in our lakehouse?*/
SELECT
    LOWER(TRIM(encounterclass)) AS encounter_type,
    COUNT(DISTINCT id) AS total_encounters,
    COUNT(DISTINCT patient) AS unique_patients

FROM healthcare_lakehouse.utilization.encounters

GROUP BY LOWER(TRIM(encounterclass))

ORDER BY total_encounters DESC;

-- COMMAND ----------

/*What historical reporting periods can our healthcare data support?*/
SELECT
    MIN(TRY_CAST(start AS TIMESTAMP))
        AS earliest_encounter,

    MAX(TRY_CAST(start AS TIMESTAMP))
        AS latest_encounter,

    COUNT(DISTINCT YEAR(
        TRY_CAST(start AS TIMESTAMP)
    )) AS years_with_data

FROM healthcare_lakehouse.utilization.encounters;



-- COMMAND ----------

/*Examining the volume of records by year*/
SELECT
    YEAR(TRY_CAST(start AS TIMESTAMP))
        AS encounter_year,

    COUNT(DISTINCT id) AS total_encounters,
    COUNT(DISTINCT patient) AS unique_patients

FROM healthcare_lakehouse.utilization.encounters

WHERE TRY_CAST(start AS TIMESTAMP) IS NOT NULL

GROUP BY encounter_year
ORDER BY encounter_year;

-- COMMAND ----------

/*What is the most frequently recorded clinical conditions*/
SELECT
    code AS diagnosis_code,
    description AS condition_name,
    COUNT(*) AS total_condition_records,
    COUNT(DISTINCT patient) AS unique_patients

FROM healthcare_lakehouse.clinical.conditions

GROUP BY code, description

ORDER BY unique_patients DESC

LIMIT 10;

-- COMMAND ----------

Replicating a healthcare ad-hoc request
Imagine that the Data Insights team receives the following request.
HC-001 · Healthcare Analytics Request

Inpatient utilization by healthcare organization

Requester: Population Health Team

Business objective: Identify healthcare organizations with the highest inpatient encounter volumes.

Required metrics: Organization name, location, inpatient admissions and unique patients.

Data sources: Patients, encounters and organizations.

Acceptance criteria: Accurate organization-level aggregation, no inflated encounter counts, and documented validation results

-- COMMAND ----------

SELECT
    o.id AS organization_id,
    o.name AS organization_name,
    o.city,
    o.state,

    COUNT(DISTINCT e.id) AS inpatient_admissions,

    COUNT(DISTINCT p.id) AS unique_patients

FROM healthcare_lakehouse.utilization.encounters e

INNER JOIN healthcare_lakehouse.patient.patients p
    ON e.patient = p.id

INNER JOIN healthcare_lakehouse.utilization.organizations o
    ON e.organization = o.id

WHERE LOWER(TRIM(e.encounterclass)) = 'inpatient'

GROUP BY
    o.id,
    o.name,
    o.city,
    o.state

ORDER BY inpatient_admissions DESC

LIMIT 10;

-- COMMAND ----------

/*Validating my analystical results*/
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT id) AS unique_encounters

FROM healthcare_lakehouse.utilization.encounters

WHERE LOWER(TRIM(encounterclass)) = 'inpatient';

-- COMMAND ----------

/*Validating accuracy*/
SELECT
    COUNT(*) AS joined_rows,
    COUNT(DISTINCT e.id) AS unique_encounters

FROM healthcare_lakehouse.utilization.encounters e

INNER JOIN healthcare_lakehouse.patient.patients p
    ON e.patient = p.id

INNER JOIN healthcare_lakehouse.utilization.organizations o
    ON e.organization = o.id

WHERE LOWER(TRIM(e.encounterclass)) = 'inpatient';

-- COMMAND ----------

/* Creating reusable SQL view*/
CREATE OR REPLACE VIEW
healthcare_lakehouse.analytics.inpatient_utilization AS

SELECT
    o.id AS organization_id,
    o.name AS organization_name,
    o.city,
    o.state,

    COUNT(DISTINCT e.id) AS inpatient_admissions,

    COUNT(DISTINCT p.id) AS unique_patients

FROM healthcare_lakehouse.utilization.encounters e

INNER JOIN healthcare_lakehouse.patient.patients p
    ON e.patient = p.id

INNER JOIN healthcare_lakehouse.utilization.organizations o
    ON e.organization = o.id

WHERE LOWER(TRIM(e.encounterclass)) = 'inpatient'

GROUP BY
    o.id,
    o.name,
    o.city,
    o.state;

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.analytics.inpatient_utilization
ORDER BY inpatient_admissions DESC
LIMIT 10;