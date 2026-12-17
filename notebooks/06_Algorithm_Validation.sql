-- Databricks notebook source
# 06 - Hospital Readmission Algorithm Validation

## Objective

Evaluate the baseline hospital readmission algorithm,
identify analytical limitations, and develop an improved
algorithm to support reliable healthcare reporting.

## Version 1 Findings

- Original encounters: 61,459
- Validated encounters: 61,459
- Inpatient discharges: 1,728
- Flagged readmissions: 449
- Baseline readmission rate: 25.98%
- Overlapping encounters: 118
- Potentially incomplete follow-up periods: 8
- Same-day readmissions: 102
- Data quality check pass rate: 100%

## Improvement Strategy

- Identify the earliest qualifying subsequent admission.
- Address overlapping encounter limitations.
- Establish discharge eligibility criteria.
- Evaluate incomplete observation periods.
- Flag potentially ambiguous same-day admissions.
- Compare algorithm versions.
- Validate results using controlled test cases.

## Expected Outcome

A transparent, reproducible, and validated educational
readmission algorithm that supports healthcare reporting.


-- COMMAND ----------

/*Investigating algorithm weaknesses*/

SELECT
    patient_id,
    encounter_id,
    admission_date,
    discharge_date,
    next_encounter_id,
    next_admission_date,
    days_to_readmission

FROM healthcare_lakehouse.analytics.readmissions_v1

WHERE next_admission_date < discharge_date

ORDER BY patient_id, admission_date;

-- COMMAND ----------

/*Investigating same-day admissions*/

SELECT
    CASE
        WHEN r.organization_id IS NULL
          OR e.organization_id IS NULL
            THEN 'Unknown organization'

        WHEN r.organization_id = e.organization_id
            THEN 'Same organization'

        ELSE 'Different organization'
    END AS organization_relationship,

    COUNT(*) AS same_day_readmissions

FROM healthcare_lakehouse.analytics.readmissions_v1 r

INNER JOIN healthcare_lakehouse.analytics.validated_encounters e
    ON r.next_encounter_id = e.encounter_id

WHERE r.readmission_flag = 1

AND CAST(r.next_admission_date AS DATE)
    = CAST(r.discharge_date AS DATE)

GROUP BY organization_relationship

ORDER BY same_day_readmissions DESC;

-- COMMAND ----------

/*Analyzing the time between admissions*/

SELECT
    CASE
        WHEN days_to_readmission < 0
            THEN '01 - Overlapping'

        WHEN next_admission_date = discharge_date
            THEN '02 - Immediate admission'

        WHEN next_admission_date
             < discharge_date + INTERVAL 1 DAY
            THEN '03 - Within 24 hours'

        WHEN next_admission_date
             <= discharge_date + INTERVAL 7 DAYS
            THEN '04 - 1 to 7 days'

        WHEN next_admission_date
             <= discharge_date + INTERVAL 14 DAYS
            THEN '05 - 8 to 14 days'

        WHEN next_admission_date
             <= discharge_date + INTERVAL 30 DAYS
            THEN '06 - Over 14 to 30 days'

        WHEN next_admission_date
             > discharge_date + INTERVAL 30 DAYS
            THEN '07 - Over 30 days'

        ELSE '08 - No subsequent admission'

    END AS readmission_interval,

    COUNT(*) AS encounter_count

FROM healthcare_lakehouse.analytics.readmissions_v1

GROUP BY readmission_interval

ORDER BY readmission_interval;


-- COMMAND ----------

/*Creating a reporting coverage configuration*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.analytics.readmission_coverage AS

SELECT
    MAX(discharge_date) AS observation_end_date,

    30 AS followup_days,

    'Latest observed encounter discharge - proxy'
        AS coverage_method

FROM healthcare_lakehouse.analytics.validated_encounters;

-- COMMAND ----------

/*Verifying Config*/

SELECT *
FROM healthcare_lakehouse.analytics.readmission_coverage;

-- COMMAND ----------

/*Creating version 2 algorithm*/

CREATE OR REPLACE TABLE
healthcare_lakehouse.analytics.readmissions_v2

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

candidate_readmissions AS (

    SELECT
        a.encounter_id,
        a.patient_id,
        a.organization_id,
        a.admission_date,
        a.discharge_date,

        b.encounter_id AS next_encounter_id,
        b.organization_id AS next_organization_id,
        b.admission_date AS next_admission_date,

        ROW_NUMBER() OVER (

            PARTITION BY a.encounter_id

            ORDER BY
                b.admission_date ASC NULLS LAST,
                b.encounter_id ASC

        ) AS candidate_rank

    FROM inpatient_encounters a

    LEFT JOIN inpatient_encounters b

        ON a.patient_id = b.patient_id

        AND a.encounter_id <> b.encounter_id

        AND b.admission_date >= a.discharge_date

        AND b.admission_date > a.admission_date

        AND b.admission_date <=
            a.discharge_date + INTERVAL 30 DAYS

),

selected_readmissions AS (

    SELECT *

    FROM candidate_readmissions

    WHERE candidate_rank = 1

),

eligibility AS (

    SELECT
        r.*,
        c.observation_end_date,

        CASE
            WHEN c.observation_end_date IS NULL
                THEN 0

            WHEN r.discharge_date + INTERVAL 30 DAYS
                 <= c.observation_end_date
                THEN 1

            ELSE 0

        END AS eligible_discharge_flag

    FROM selected_readmissions r

    CROSS JOIN
        healthcare_lakehouse.analytics.readmission_coverage c

)

SELECT
    encounter_id,
    patient_id,
    organization_id,
    admission_date,
    discharge_date,

    next_encounter_id,
    next_organization_id,
    next_admission_date,

    observation_end_date,
    eligible_discharge_flag,

    ROUND(
        TIMESTAMPDIFF(
            SECOND,
            discharge_date,
            next_admission_date
        ) / 86400.0, 2
    ) AS days_to_readmission,

    CASE
        WHEN next_encounter_id IS NOT NULL
            THEN 1
        ELSE 0
    END AS observed_readmission_flag,

    CASE
        WHEN eligible_discharge_flag = 0
            THEN NULL

        WHEN next_encounter_id IS NOT NULL
            THEN 1

        ELSE 0
    END AS readmission_flag,

    CASE
        WHEN next_encounter_id IS NOT NULL

        AND CAST(next_admission_date AS DATE)
            = CAST(discharge_date AS DATE)

            THEN 1

        ELSE 0
    END AS same_day_review_flag,

    CASE
        WHEN observation_end_date IS NULL
            THEN 'Unknown observation coverage'

        WHEN eligible_discharge_flag = 0
            THEN 'Insufficient follow-up'

        ELSE 'Eligible'

    END AS eligibility_status,

    CASE
        WHEN next_encounter_id IS NULL
            THEN 'No qualifying admission'

        WHEN organization_id IS NULL
          OR next_organization_id IS NULL
            THEN 'Unknown organization'

        WHEN organization_id = next_organization_id
            THEN 'Same organization'

        ELSE 'Different organization'

    END AS organization_relationship,

    'V2.0' AS algorithm_version,

    CURRENT_TIMESTAMP() AS processed_timestamp

FROM eligibility;

-- COMMAND ----------

/*Verifying my Version 2 table*/

SELECT *
FROM healthcare_lakehouse.analytics.readmissions_v2
LIMIT 20;

-- COMMAND ----------

/*Checking record count*/

SELECT
    COUNT(*) AS total_discharges,

    COUNT(DISTINCT encounter_id)
        AS unique_discharges,

    SUM(eligible_discharge_flag)
        AS eligible_discharges,

    COUNT_IF(eligible_discharge_flag = 0)
        AS excluded_discharges,

    SUM(observed_readmission_flag)
        AS observed_readmissions,

    SUM(readmission_flag)
        AS eligible_readmissions,

    SUM(same_day_review_flag)
        AS same_day_review_count

FROM healthcare_lakehouse.analytics.readmissions_v2;

-- COMMAND ----------

/*Calculating my refined readmission rate*/

SELECT
    COUNT(*) AS total_discharges,

    SUM(eligible_discharge_flag)
        AS eligible_discharges,

    COUNT_IF(eligible_discharge_flag = 0)
        AS excluded_discharges,

    COALESCE(SUM(readmission_flag), 0)
        AS total_readmissions,

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(SUM(eligible_discharge_flag), 0),
        2
    ) AS refined_readmission_rate

FROM healthcare_lakehouse.analytics.readmissions_v2;

-- COMMAND ----------

/*Creating a view comparing alogrithms*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.analytics.readmission_version_comparison AS

SELECT
    v1.encounter_id,
    v1.patient_id,
    v1.discharge_date,

    v1.next_encounter_id AS v1_next_encounter_id,
    v2.next_encounter_id AS v2_next_encounter_id,

    v1.readmission_flag AS v1_readmission_flag,

    v2.observed_readmission_flag
        AS v2_observed_readmission_flag,

    v2.readmission_flag AS v2_readmission_flag,

    v2.eligible_discharge_flag,

    v2.same_day_review_flag,

    CASE
        WHEN v2.eligible_discharge_flag = 0
            THEN 'Excluded - insufficient follow-up'

        WHEN v1.readmission_flag = 0
         AND v2.readmission_flag = 1
            THEN 'New readmission identified'

        WHEN v1.readmission_flag = 1
         AND v2.readmission_flag = 0
            THEN 'Previous readmission removed'

        WHEN v1.readmission_flag = 1
         AND v2.readmission_flag = 1
            THEN 'Readmission unchanged'

        ELSE 'Non-readmission unchanged'

    END AS comparison_status

FROM healthcare_lakehouse.analytics.readmissions_v1 v1

INNER JOIN healthcare_lakehouse.analytics.readmissions_v2 v2
    ON v1.encounter_id = v2.encounter_id;

-- COMMAND ----------

/*Summarizing the changes*/

SELECT
    comparison_status,
    COUNT(*) AS encounter_count,

    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage_of_discharges

FROM healthcare_lakehouse.analytics.readmission_version_comparison

GROUP BY comparison_status

ORDER BY encounter_count DESC;

-- COMMAND ----------

/*Identifying newly identified readmissions*/

SELECT
    encounter_id,
    patient_id,
    discharge_date,
    v1_next_encounter_id,
    v2_next_encounter_id,
    v1_readmission_flag,
    v2_readmission_flag,
    comparison_status

FROM healthcare_lakehouse.analytics.readmission_version_comparison

WHERE comparison_status = 'New readmission identified'

ORDER BY patient_id, discharge_date;

-- COMMAND ----------

/*Compaing overall algorithm performance*/

SELECT
    'Version 1' AS algorithm_version,

    COUNT(*) AS total_discharges,

    COUNT(*) AS reporting_denominator,

    0 AS excluded_discharges,

    SUM(readmission_flag) AS readmissions,

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(COUNT(*), 0), 2
    ) AS readmission_rate

FROM healthcare_lakehouse.analytics.readmissions_v1

UNION ALL

SELECT
    'Version 2',

    COUNT(*),

    SUM(eligible_discharge_flag),

    COUNT_IF(eligible_discharge_flag = 0),

    SUM(readmission_flag),

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(SUM(eligible_discharge_flag), 0), 2
    )

FROM healthcare_lakehouse.analytics.readmissions_v2;

-- COMMAND ----------

/*Creating a controlled synthetic*/

CREATE OR REPLACE TABLE
healthcare_lakehouse.quality.readmission_test_encounters

USING DELTA AS

SELECT
    test_id,
    encounter_id,
    patient_id,
    CAST(admission AS TIMESTAMP) AS admission_date,
    CAST(discharge AS TIMESTAMP) AS discharge_date

FROM VALUES

-- TC-001: 15-day readmission
('TC-001','A1','P1','2025-01-01','2025-01-05'),
('TC-001','A2','P1','2025-01-20','2025-01-22'),

-- TC-002: Exactly 30 days
('TC-002','B1','P2','2025-01-01','2025-01-05'),
('TC-002','B2','P2','2025-02-04','2025-02-06'),

-- TC-003: 31 days
('TC-003','C1','P3','2025-01-01','2025-01-05'),
('TC-003','C2','P3','2025-02-05','2025-02-07'),

-- TC-004: No readmission
('TC-004','D1','P4','2025-01-01','2025-01-05'),

-- TC-005: Same-day admission
('TC-005','E1','P5','2025-01-01','2025-01-05'),
('TC-005','E2','P5','2025-01-05','2025-01-07'),

-- TC-006: Overlapping admission
('TC-006','F1','P6','2025-01-01','2025-01-10'),
('TC-006','F2','P6','2025-01-05','2025-01-08'),

-- TC-007: Overlap followed by readmission
('TC-007','G1','P7','2025-01-01','2025-01-10'),
('TC-007','G2','P7','2025-01-05','2025-01-08'),
('TC-007','G3','P7','2025-01-15','2025-01-20'),

-- TC-008: Insufficient follow-up
('TC-008','H1','P8','2025-03-15','2025-03-20'),

-- TC-009: Different patients
('TC-009','I1','P9','2025-01-01','2025-01-05'),
('TC-009','I2','P10','2025-01-15','2025-01-18'),

-- TC-010: Multiple qualifying admissions
('TC-010','J1','P11','2025-01-01','2025-01-05'),
('TC-010','J2','P11','2025-01-10','2025-01-12'),
('TC-010','J3','P11','2025-01-20','2025-01-22')

AS t(
    test_id,
    encounter_id,
    patient_id,
    admission,
    discharge
);

-- COMMAND ----------

/*Creating test table*/

CREATE OR REPLACE TABLE
healthcare_lakehouse.quality.readmission_expected_results

USING DELTA AS

SELECT *

FROM VALUES

('TC-001','A1','15-day readmission',1,'A2',0),
('TC-002','B1','Exactly 30 days',1,'B2',0),
('TC-003','C1','31-day admission',0,NULL,0),
('TC-004','D1','No readmission',0,NULL,0),
('TC-005','E1','Same-day admission',1,'E2',1),
('TC-006','F1','Overlapping admission',0,NULL,0),
('TC-007','G1','Overlap followed by readmission',1,'G3',0),
('TC-008','H1','Insufficient follow-up',NULL,NULL,0),
('TC-009','I1','Different patient',0,NULL,0),
('TC-010','J1','Multiple admissions',1,'J2',0)

AS t(
    test_id,
    encounter_id,
    test_description,
    expected_flag,
    expected_next_encounter_id,
    expected_same_day_flag
);

-- COMMAND ----------

/*Executing automated algorithm tests*/

CREATE OR REPLACE TABLE
healthcare_lakehouse.quality.algorithm_test_results

USING DELTA AS

WITH candidate_readmissions AS (

    SELECT
        a.test_id,
        a.encounter_id,
        a.discharge_date,

        b.encounter_id AS next_encounter_id,
        b.admission_date AS next_admission_date,

        ROW_NUMBER() OVER (

            PARTITION BY a.test_id, a.encounter_id

            ORDER BY
                b.admission_date ASC NULLS LAST,
                b.encounter_id ASC

        ) AS candidate_rank

    FROM
        healthcare_lakehouse.quality.readmission_test_encounters a

    LEFT JOIN
        healthcare_lakehouse.quality.readmission_test_encounters b

        ON a.test_id = b.test_id

        AND a.patient_id = b.patient_id

        AND a.encounter_id <> b.encounter_id

        AND b.admission_date >= a.discharge_date

        AND b.admission_date > a.admission_date

        AND b.admission_date <=
            a.discharge_date + INTERVAL 30 DAYS

),

actual_results AS (

    SELECT
        test_id,
        encounter_id,
        next_encounter_id,

        CASE

            WHEN discharge_date + INTERVAL 30 DAYS
                > TIMESTAMP '2025-03-31 23:59:59'
                THEN NULL

            WHEN next_encounter_id IS NOT NULL
                THEN 1

            ELSE 0

        END AS actual_flag,

        CASE
            WHEN next_encounter_id IS NOT NULL

            AND CAST(next_admission_date AS DATE)
                = CAST(discharge_date AS DATE)

                THEN 1

            ELSE 0
        END AS actual_same_day_flag

    FROM candidate_readmissions

    WHERE candidate_rank = 1

)

SELECT
    e.test_id,
    e.test_description,
    e.encounter_id,

    e.expected_flag,
    a.actual_flag,

    e.expected_next_encounter_id,
    a.next_encounter_id AS actual_next_encounter_id,

    e.expected_same_day_flag,
    a.actual_same_day_flag,

    CASE
        WHEN a.encounter_id IS NOT NULL

        AND (e.expected_flag <=> a.actual_flag)

        AND (
            e.expected_next_encounter_id
            <=> a.next_encounter_id
        )

        AND (
            e.expected_same_day_flag
            <=> a.actual_same_day_flag
        )

            THEN 'PASS'

        ELSE 'FAIL'

    END AS test_status,

    'V2.0' AS algorithm_version,

    CURRENT_TIMESTAMP() AS test_timestamp

FROM healthcare_lakehouse.quality.readmission_expected_results e

LEFT JOIN actual_results a

    ON e.test_id = a.test_id

    AND e.encounter_id = a.encounter_id;

-- COMMAND ----------

/*Reviewing test results*/

SELECT *
FROM healthcare_lakehouse.quality.algorithm_test_results

ORDER BY test_id;

-- COMMAND ----------

/*Creating test pass rate*/

SELECT
    COUNT(*) AS total_tests,

    COUNT_IF(test_status = 'PASS')
        AS passed_tests,

    COUNT_IF(test_status = 'FAIL')
        AS failed_tests,

    ROUND(
        100.0 * COUNT_IF(test_status = 'PASS')
        / NULLIF(COUNT(*), 0), 2
    ) AS test_pass_rate

FROM healthcare_lakehouse.quality.algorithm_test_results;

-- COMMAND ----------

/*Validating V2 against the healthcare lakehouse*/

SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT encounter_id)
        AS unique_encounters,

    COUNT(*) - COUNT(DISTINCT encounter_id)
        AS duplicate_or_missing_encounter_ids,

    COUNT_IF(
        next_admission_date < discharge_date
    ) AS overlapping_selected_admissions,

    COUNT_IF(
        next_admission_date >
            discharge_date + INTERVAL 30 DAYS
    ) AS outside_readmission_window,

    COUNT_IF(
        eligible_discharge_flag = 0
        AND readmission_flag IS NOT NULL
    ) AS invalid_excluded_records,

    COUNT_IF(
        eligible_discharge_flag = 1
        AND readmission_flag IS NULL
    ) AS missing_eligible_flags,

    COUNT_IF(
        next_encounter_id = encounter_id
    ) AS self_referenced_encounters,

    COUNT_IF(
        readmission_flag = 1
        AND next_encounter_id IS NULL
    ) AS missing_readmission_references

FROM healthcare_lakehouse.analytics.readmissions_v2;

-- COMMAND ----------

/*Reconciling V1 and V2 populations*/

SELECT
    COUNT_IF(v1.encounter_id IS NOT NULL)
        AS version_1_records,

    COUNT_IF(v2.encounter_id IS NOT NULL)
        AS version_2_records,

    COUNT_IF(v1.encounter_id IS NULL)
        AS missing_from_version_1,

    COUNT_IF(v2.encounter_id IS NULL)
        AS missing_from_version_2,

    COUNT_IF(
        v1.encounter_id IS NOT NULL
        AND v2.encounter_id IS NOT NULL
    ) AS matched_records

FROM healthcare_lakehouse.analytics.readmissions_v1 v1

FULL OUTER JOIN
healthcare_lakehouse.analytics.readmissions_v2 v2

ON v1.encounter_id = v2.encounter_id;

-- COMMAND ----------

/*Creating a consolidated Version 2 validation summary*/

WITH baseline AS (

    SELECT
        COUNT(*) AS v1_discharges,

        SUM(readmission_flag) AS v1_readmissions,

        ROUND(
            100.0 * SUM(readmission_flag)
            / NULLIF(COUNT(*), 0), 2
        ) AS v1_rate

    FROM healthcare_lakehouse.analytics.readmissions_v1

),

refined AS (

    SELECT
        COUNT(*) AS v2_discharges,

        SUM(eligible_discharge_flag)
            AS v2_eligible_discharges,

        COUNT_IF(eligible_discharge_flag = 0)
            AS v2_excluded_discharges,

        SUM(readmission_flag)
            AS v2_readmissions,

        ROUND(
            100.0 * SUM(readmission_flag)
            / NULLIF(SUM(eligible_discharge_flag), 0), 2
        ) AS v2_rate,

        SUM(same_day_review_flag)
            AS same_day_review_count,

        COUNT_IF(
            next_admission_date < discharge_date
        ) AS remaining_selected_overlaps

    FROM healthcare_lakehouse.analytics.readmissions_v2

),

comparison AS (

    SELECT
        COUNT_IF(
            comparison_status = 'New readmission identified'
        ) AS newly_identified_readmissions,

        COUNT_IF(
            comparison_status = 'Previous readmission removed'
        ) AS removed_readmissions,

        COUNT_IF(
            comparison_status =
                'Excluded - insufficient follow-up'

            AND v1_readmission_flag = 1
        ) AS excluded_previous_readmissions

    FROM
        healthcare_lakehouse.analytics.readmission_version_comparison

),

testing AS (

    SELECT
        COUNT(*) AS total_tests,

        COUNT_IF(test_status = 'PASS')
            AS passed_tests,

        COUNT_IF(test_status = 'FAIL')
            AS failed_tests,

        ROUND(
            100.0 * COUNT_IF(test_status = 'PASS')
            / NULLIF(COUNT(*), 0), 2
        ) AS test_pass_rate

    FROM healthcare_lakehouse.quality.algorithm_test_results

)

SELECT
    b.*,
    r.*,

    ROUND(r.v2_rate - b.v1_rate, 2)
        AS rate_change_percentage_points,

    c.*,
    t.*

FROM baseline b
CROSS JOIN refined r
CROSS JOIN comparison c
CROSS JOIN testing t;

-- COMMAND ----------

Final Algorithm Evaluation

## Summary

A baseline and refined 30-day hospital readmission algorithm were developed using Databricks SQL within a domain-based healthcare lakehouse containing 61,459 synthetic healthcare encounter records.

## Baseline Algorithm Findings

Version 1 identified 449 potential readmissions across 1,728 inpatient discharges, resulting in a baseline readmission rate of 25.98%.

Further analysis identified 118 overlapping encounter candidates, eight potentially incomplete follow-up periods, and 102 same-day readmissions requiring additional investigation.

## Algorithm Improvements

Version 2 introduced conditional self-joins, subsequent admission selection, discharge eligibility criteria, and same-day admission review flags.

## Validation Results

- Identified four additional qualifying readmissions.
- Excluded eight discharges with insufficient estimated follow-up.
- Reduced selected overlapping admission candidates from 118 to zero.
- Preserved all 1,728 inpatient discharge records for analytical traceability.
- Reconciled all changes in readmission classifications.
- Successfully passed all 10 controlled algorithm test cases.
- Adjusted the readmission rate from 25.98% to 26.28%.

## Conclusion

The refined algorithm demonstrated improved adherence to defined analytical business rules, reporting eligibility, and transparency. Structured validation and reconciliation established a reproducible methodology for healthcare reporting.

## Recommendations

- Investigate same-day admissions for potential transfers.
- Incorporate documented patient-level observation coverage.
- Evaluate planned admission and mortality exclusions.
- Expand automated regression testing.
- Establish recurring data quality monitoring.

## Limitations

This algorithm uses synthetic healthcare data and represents an educational readmission measure rather than an official CMS quality measure. The results should not be interpreted as actual hospital performance or clinical outcomes.

-- COMMAND ----------

/*Creating permanant algorithm performance view*/

CREATE OR REPLACE VIEW
healthcare_lakehouse.reporting.readmission_algorithm_performance AS

SELECT
    'Version 1' AS algorithm_version,
    COUNT(*) AS total_discharges,
    COUNT(*) AS eligible_discharges,
    0 AS excluded_discharges,
    SUM(readmission_flag) AS readmissions,

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(COUNT(*), 0), 2
    ) AS readmission_rate

FROM healthcare_lakehouse.analytics.readmissions_v1

UNION ALL

SELECT
    'Version 2',
    COUNT(*),
    SUM(eligible_discharge_flag),
    COUNT_IF(eligible_discharge_flag = 0),
    SUM(readmission_flag),

    ROUND(
        100.0 * SUM(readmission_flag)
        / NULLIF(SUM(eligible_discharge_flag), 0), 2
    )

FROM healthcare_lakehouse.analytics.readmissions_v2;

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.reporting.readmission_algorithm_performance;