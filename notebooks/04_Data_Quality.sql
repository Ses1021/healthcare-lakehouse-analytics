-- Databricks notebook source
# 04 - Healthcare Data Quality Assessment

## Objective

Evaluate healthcare datasets for accuracy, completeness,
consistency, uniqueness, and referential integrity.

## Business Purpose

Ensure healthcare data is reliable before developing
curated algorithms and publishing analytical reports.

## Validation Dimensions

- Completeness
- Uniqueness
- Validity
- Referential integrity
- Consistency
- Temporal coverage

## Deliverables

- Data quality validation framework
- Historical validation results
- Data quality issue register
- Validated analytical datasets
- Data quality improvement recommendations


-- COMMAND ----------

/* Identifying missing patient information*/
SELECT
    COUNT(*) AS total_records,

    COUNT_IF(id IS NULL OR TRIM(id) = '')
        AS missing_patient_id,

    COUNT_IF(birthdate IS NULL)
        AS missing_birthdate,

    COUNT_IF(gender IS NULL OR TRIM(gender) = '')
        AS missing_gender,

    COUNT_IF(race IS NULL OR TRIM(race) = '')
        AS missing_race

FROM healthcare_lakehouse.patient.patients;

-- COMMAND ----------

/* Calculating percentage of completeness */
SELECT
    COUNT(*) AS total_records,

    ROUND(
        100.0 * COUNT_IF(
            id IS NOT NULL AND TRIM(id) <> ''
        ) / NULLIF(COUNT(*), 0), 2
    ) AS patient_id_completeness,

    ROUND(
        100.0 * COUNT_IF(birthdate IS NOT NULL)
        / NULLIF(COUNT(*), 0), 2
    ) AS birthdate_completeness,

    ROUND(
        100.0 * COUNT_IF(
            gender IS NOT NULL AND TRIM(gender) <> ''
        ) / NULLIF(COUNT(*), 0), 2
    ) AS gender_completeness

FROM healthcare_lakehouse.patient.patients;

-- COMMAND ----------

/* Identifying duplicate patient records */
SELECT
    id AS patient_id,
    COUNT(*) AS record_count

FROM healthcare_lakehouse.patient.patients

WHERE id IS NOT NULL

GROUP BY id
HAVING COUNT(*) > 1

ORDER BY record_count DESC;

-- COMMAND ----------

/* Identifying duplicate encounters */
SELECT
    id AS encounter_id,
    COUNT(*) AS record_count

FROM healthcare_lakehouse.utilization.encounters

WHERE id IS NOT NULL

GROUP BY id
HAVING COUNT(*) > 1

ORDER BY record_count DESC;

-- COMMAND ----------

/* Validating Healthcare encounter dates */
SELECT
    id AS encounter_id,
    patient AS patient_id,
    start AS admission_date,
    stop AS discharge_date,
    encounterclass

FROM healthcare_lakehouse.utilization.encounters

WHERE TRY_CAST(stop AS TIMESTAMP)
    < TRY_CAST(start AS TIMESTAMP);

-- COMMAND ----------

/* Checking for unparseable dates */
/*TRY_CAST returns NULL when a value cannot be converted*/

SELECT
    COUNT(*) AS total_encounters,

    COUNT_IF(
        TRY_CAST(start AS TIMESTAMP) IS NULL
    ) AS invalid_admission_dates,

    COUNT_IF(
        TRY_CAST(stop AS TIMESTAMP) IS NULL
    ) AS invalid_discharge_dates,

    COUNT_IF(
        TRY_CAST(stop AS TIMESTAMP)
        < TRY_CAST(start AS TIMESTAMP)
    ) AS reversed_encounter_dates

FROM healthcare_lakehouse.utilization.encounters;

-- COMMAND ----------

/*Confirming that encounters are associated with valid patients and healthcare organizations*/
SELECT
    e.id AS encounter_id,
    e.patient AS patient_id

FROM healthcare_lakehouse.utilization.encounters e

LEFT ANTI JOIN healthcare_lakehouse.patient.patients p
    ON e.patient = p.id;

-- COMMAND ----------

SELECT
    e.id AS encounter_id,
    e.organization AS organization_id

FROM healthcare_lakehouse.utilization.encounters e

LEFT ANTI JOIN
healthcare_lakehouse.utilization.organizations o
    ON e.organization = o.id;

-- COMMAND ----------

SELECT
    c.patient,
    c.encounter,
    c.code,
    c.description

FROM healthcare_lakehouse.clinical.conditions c

LEFT ANTI JOIN
healthcare_lakehouse.utilization.encounters e
    ON c.encounter = e.id;

-- COMMAND ----------

/*Validating clinical data consistency
This check goes beyond verifying that records exist. It verifies whether related healthcare records are consistent*/

SELECT
    c.encounter AS encounter_id,
    c.patient AS condition_patient,
    e.patient AS encounter_patient,
    c.code,
    c.description

FROM healthcare_lakehouse.clinical.conditions c

INNER JOIN
healthcare_lakehouse.utilization.encounters e
    ON c.encounter = e.id

WHERE NOT (c.patient <=> e.patient);

-- COMMAND ----------

/*Validating patient birthdates*/
SELECT
    id,
    birthdate,
    deathdate

FROM healthcare_lakehouse.patient.patients

WHERE TRY_CAST(birthdate AS DATE) > CURRENT_DATE()

OR TRY_CAST(deathdate AS DATE)
    < TRY_CAST(birthdate AS DATE)

OR TRY_CAST(birthdate AS DATE) IS NULL;

-- COMMAND ----------

/*identifying encounters that occurred before the patient's birthdate*/
SELECT
    e.id AS encounter_id,
    p.id AS patient_id,
    p.birthdate,
    e.start AS encounter_date

FROM healthcare_lakehouse.utilization.encounters e

INNER JOIN healthcare_lakehouse.patient.patients p
    ON e.patient = p.id

WHERE TRY_CAST(e.start AS DATE)
    < TRY_CAST(p.birthdate AS DATE);

-- COMMAND ----------

/*Creating validation table*/

CREATE TABLE IF NOT EXISTS
healthcare_lakehouse.quality.validation_results (

    check_id STRING,
    dataset_name STRING,
    quality_dimension STRING,
    check_name STRING,
    total_records BIGINT,
    failed_records BIGINT,
    pass_rate DOUBLE,
    status STRING,
    validation_timestamp TIMESTAMP

)
USING DELTA;

-- COMMAND ----------

/* Verifing the table*/

DESCRIBE TABLE
healthcare_lakehouse.quality.validation_results;

-- COMMAND ----------

/*Validation check*/
INSERT INTO
healthcare_lakehouse.quality.validation_results

WITH validation AS (

    SELECT
        COUNT(*) AS total_records,

        COUNT_IF(
            id IS NULL OR TRIM(id) = ''
        ) AS failed_records

    FROM healthcare_lakehouse.patient.patients

)

SELECT
    'DQ-001',
    'patient.patients',
    'Completeness',
    'Missing patient identifiers',
    total_records,
    failed_records,

    ROUND(
        100.0 * (total_records - failed_records)
        / NULLIF(total_records, 0), 2
    ),

    CASE
        WHEN total_records = 0 THEN 'NO DATA'
        WHEN failed_records = 0 THEN 'PASS'
        ELSE 'FAIL'
    END,

    CURRENT_TIMESTAMP()

FROM validation;

-- COMMAND ----------

/*Verify my results*/

SELECT *
FROM healthcare_lakehouse.quality.validation_results;

-- COMMAND ----------

/*Recording the first validation check*/

INSERT INTO
healthcare_lakehouse.quality.validation_results

WITH validation AS (

    SELECT
        COUNT(*) AS total_records,

        COUNT_IF(
            id IS NULL OR TRIM(id) = ''
        ) AS failed_records

    FROM healthcare_lakehouse.patient.patients

)

SELECT
    'DQ-001',
    'patient.patients',
    'Completeness',
    'Missing patient identifiers',
    total_records,
    failed_records,

    ROUND(
        100.0 * (total_records - failed_records)
        / NULLIF(total_records, 0), 2
    ),

    CASE
        WHEN total_records = 0 THEN 'NO DATA'
        WHEN failed_records = 0 THEN 'PASS'
        ELSE 'FAIL'
    END,

    CURRENT_TIMESTAMP()

FROM validation;

-- COMMAND ----------

/*verifying results*/

SELECT *
FROM healthcare_lakehouse.quality.validation_results;

-- COMMAND ----------

/*Creating a reusable validation framework*/

INSERT INTO
healthcare_lakehouse.quality.validation_results

WITH quality_checks AS (

    SELECT
        'DQ-002' AS check_id,
        'utilization.encounters' AS dataset_name,
        'Completeness' AS quality_dimension,
        'Missing encounter identifiers' AS check_name,
        COUNT(*) AS total_records,
        COUNT_IF(
            id IS NULL OR TRIM(id) = ''
        ) AS failed_records

    FROM healthcare_lakehouse.utilization.encounters

    UNION ALL

    SELECT
        'DQ-003',
        'utilization.encounters',
        'Validity',
        'Discharge before admission',
        COUNT(*),
        COUNT_IF(
            TRY_CAST(stop AS TIMESTAMP)
            < TRY_CAST(start AS TIMESTAMP)
        )

    FROM healthcare_lakehouse.utilization.encounters

    UNION ALL

    SELECT
        'DQ-004',
        'utilization.encounters',
        'Validity',
        'Missing or invalid encounter timestamps',
        COUNT(*),
        COUNT_IF(
            TRY_CAST(start AS TIMESTAMP) IS NULL
            OR TRY_CAST(stop AS TIMESTAMP) IS NULL
        )

    FROM healthcare_lakehouse.utilization.encounters

    UNION ALL

    SELECT
        'DQ-005',
        'patient.patients',
        'Uniqueness',
        'Excess duplicate patient records',
        COUNT(*),
        COUNT(id) - COUNT(DISTINCT id)

    FROM healthcare_lakehouse.patient.patients

    UNION ALL

    SELECT
        'DQ-006',
        'utilization.encounters',
        'Uniqueness',
        'Excess duplicate encounter records',
        COUNT(*),
        COUNT(id) - COUNT(DISTINCT id)

    FROM healthcare_lakehouse.utilization.encounters

)

SELECT
    check_id,
    dataset_name,
    quality_dimension,
    check_name,
    total_records,
    failed_records,

    ROUND(
        100.0 * (total_records - failed_records)
        / NULLIF(total_records, 0), 2
    ),

    CASE
        WHEN total_records = 0 THEN 'NO DATA'
        WHEN failed_records = 0 THEN 'PASS'
        ELSE 'FAIL'
    END,

    CURRENT_TIMESTAMP()

FROM quality_checks;

-- COMMAND ----------

/*Creating my data quality reporting view*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.data_quality_scorecard AS

WITH ranked_results AS (

    SELECT
        *,

        ROW_NUMBER() OVER (
            PARTITION BY check_id
            ORDER BY validation_timestamp DESC
        ) AS row_num

    FROM healthcare_lakehouse.quality.validation_results

)

SELECT
    check_id,
    dataset_name,
    quality_dimension,
    check_name,
    total_records,
    failed_records,
    pass_rate,
    status,
    validation_timestamp

FROM ranked_results

WHERE row_num = 1;

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.reporting.data_quality_scorecard

ORDER BY check_id;

-- COMMAND ----------

/*Data qulaity summary*/

SELECT
    COUNT(*) AS total_checks,

    COUNT_IF(status = 'PASS')
        AS passed_checks,

    COUNT_IF(status = 'FAIL')
        AS failed_checks,

    COUNT_IF(status = 'NO DATA')
        AS unavailable_checks,

    ROUND(
        100.0 * COUNT_IF(status = 'PASS')
        / NULLIF(COUNT(*), 0), 2
    ) AS overall_check_pass_rate

FROM healthcare_lakehouse.reporting.data_quality_scorecard;

-- COMMAND ----------

/*Creating validated encounters view
This algorithm improves healthcare data quality, consistency, and reliability by standardizing timestamps, normalizing encounter types, removing duplicate records, excluding conflicting encounter IDs, validating patient references, and verifying encounter dates to ensure accurate reporting and length-of-stay calculations.*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.analytics.validated_encounters AS

WITH standardized AS (

    SELECT
        id AS encounter_id,
        patient AS patient_id,
        organization AS organization_id,

        TRY_CAST(start AS TIMESTAMP)
            AS admission_date,

        TRY_CAST(stop AS TIMESTAMP)
            AS discharge_date,

        LOWER(TRIM(encounterclass))
            AS encounter_type

    FROM healthcare_lakehouse.utilization.encounters

),

unique_encounters AS (

    SELECT DISTINCT *
    FROM standardized

),

checked_encounters AS (

    SELECT
        *,

        COUNT(*) OVER (
            PARTITION BY encounter_id
        ) AS id_count

    FROM unique_encounters

)

SELECT
    encounter_id,
    patient_id,
    organization_id,
    admission_date,
    discharge_date,
    encounter_type

FROM checked_encounters e

WHERE encounter_id IS NOT NULL
    AND TRIM(encounter_id) <> ''

    AND patient_id IS NOT NULL
    AND TRIM(patient_id) <> ''

    AND admission_date IS NOT NULL
    AND discharge_date IS NOT NULL
    AND discharge_date >= admission_date

    AND encounter_type IS NOT NULL
    AND encounter_type <> ''

    AND id_count = 1

    AND EXISTS (

        SELECT 1
        FROM healthcare_lakehouse.patient.patients p
        WHERE p.id = e.patient_id

    );

-- COMMAND ----------

/*Reconciling the original datasets*/

WITH source_data AS (

    SELECT COUNT(*) AS source_records

    FROM healthcare_lakehouse.utilization.encounters

),

validated_data AS (

    SELECT COUNT(*) AS validated_records

    FROM healthcare_lakehouse.analytics.validated_encounters

)

SELECT
    source_records,
    validated_records,

    source_records - validated_records
        AS removed_records,

    ROUND(
        100.0 * validated_records
        / NULLIF(source_records, 0), 2
    ) AS record_retention_rate

FROM source_data

CROSS JOIN validated_data;

-- COMMAND ----------

/*Validating the validated dataset*/

SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT encounter_id)
        AS unique_encounters,

    COUNT_IF(patient_id IS NULL)
        AS missing_patients,

    COUNT_IF(
        discharge_date < admission_date
    ) AS invalid_dates,

    COUNT_IF(
        admission_date IS NULL
        OR discharge_date IS NULL
    ) AS missing_dates

FROM healthcare_lakehouse.analytics.validated_encounters;

-- COMMAND ----------

My acceptance criteria are:
- Total records equal unique encounters.
- Zero missing patient IDs.
- Zero invalid encounter dates.
- Zero missing encounter dates.
- A nonempty dataset suitable for the intended analysis.