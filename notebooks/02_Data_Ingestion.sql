-- Databricks notebook source
# 02 - Healthcare Data Ingestion

## Objective

Ingest synthetic healthcare datasets into a centralized
Databricks Lakehouse using domain-based schemas.

## Data Source

Synthea synthetic healthcare datasets.

## Ingestion Strategy

- Organize datasets by healthcare business domain.
- Store healthcare records using Delta Lake.
- Preserve original source data.
- Verify successful ingestion through record counts.
- Validate table structures and storage formats.

## Expected Outcome

A centralized healthcare lakehouse containing patient,
clinical, and healthcare utilization datasets that can
support analytical and reporting initiatives.


-- COMMAND ----------

SHOW TABLES IN healthcare_lakehouse.patient;

-- COMMAND ----------

SHOW TABLES IN healthcare_lakehouse.clinical;

-- COMMAND ----------

SHOW TABLES IN healthcare_lakehouse.utilization;

-- COMMAND ----------

SELECT 'patients' AS dataset, COUNT(*) AS record_count
FROM healthcare_lakehouse.patient.patients

UNION ALL

SELECT 'encounters', COUNT(*)
FROM healthcare_lakehouse.utilization.encounters

UNION ALL

SELECT 'organizations', COUNT(*)
FROM healthcare_lakehouse.utilization.organizations

UNION ALL

SELECT 'providers', COUNT(*)
FROM healthcare_lakehouse.utilization.providers

UNION ALL

SELECT 'conditions', COUNT(*)
FROM healthcare_lakehouse.clinical.conditions

UNION ALL

SELECT 'medications', COUNT(*)
FROM healthcare_lakehouse.clinical.medications

UNION ALL

SELECT 'procedures', COUNT(*)
FROM healthcare_lakehouse.clinical.procedures

UNION ALL

SELECT 'observations', COUNT(*)
FROM healthcare_lakehouse.clinical.observations

ORDER BY record_count DESC;

-- COMMAND ----------

CREATE TABLE IF NOT EXISTS
healthcare_lakehouse.quality.ingestion_audit (
    dataset_name STRING,
    record_count BIGINT,
    audit_timestamp TIMESTAMP
)
USING DELTA;

-- COMMAND ----------

INSERT INTO healthcare_lakehouse.quality.ingestion_audit

SELECT 'patients', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.patient.patients

UNION ALL

SELECT 'encounters', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.utilization.encounters

UNION ALL

SELECT 'conditions', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.clinical.conditions

UNION ALL

SELECT 'organizations', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.utilization.organizations

UNION ALL

SELECT 'providers', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.utilization.providers

UNION ALL

SELECT 'medications', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.clinical.medications

UNION ALL

SELECT 'procedures', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.clinical.procedures

UNION ALL

SELECT 'observations', COUNT(*), CURRENT_TIMESTAMP()
FROM healthcare_lakehouse.clinical.observations;

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.quality.ingestion_audit
ORDER BY audit_timestamp DESC, dataset_name;