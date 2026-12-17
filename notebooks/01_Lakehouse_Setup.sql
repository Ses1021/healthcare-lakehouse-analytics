-- Databricks notebook source
Healthcare Lakehouse Project#

Project Overview

This project simulates a healthcare analytics environment
using Databricks, Delta Lake, Unity Catalog, and SQL.

Business Objective

Analyze healthcare utilization, hospital readmissions,
population health trends, and data quality to support
healthcare reporting and business decisions.

Project Goals

- Develop a domain-based healthcare lakehouse.
- Integrate multiple healthcare datasets.
- Process ad-hoc healthcare data requests.
- Develop and validate healthcare algorithms.
- Identify data quality improvement opportunities.
- Evaluate reporting feasibility.
- Communicate analytical findings to stakeholders.

Data Privacy

All datasets used in this project are synthetic.
No real patient information or employer data is used.

Technologies

- Databricks
- Delta Lake
- Unity Catalog
- SQL
- Power BI
- GitHub

## Author

Se Seung Oh


-- COMMAND ----------

SELECT
    CURRENT_DATE() AS current_date,
    CURRENT_USER() AS current_user,
    CURRENT_CATALOG() AS current_catalog,
    CURRENT_SCHEMA() AS current_schema;

-- COMMAND ----------

CREATE CATALOG IF NOT EXISTS healthcare_lakehouse;

-- COMMAND ----------

SHOW CATALOGS;

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS
healthcare_lakehouse.patient;

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS
healthcare_lakehouse.clinical;

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS
healthcare_lakehouse.utilization;

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS
healthcare_lakehouse.analytics;

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS
healthcare_lakehouse.quality;

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS
healthcare_lakehouse.reporting;

-- COMMAND ----------

SHOW SCHEMAS IN healthcare_lakehouse;

-- COMMAND ----------

COMMENT ON SCHEMA healthcare_lakehouse.patient
IS 'Patient demographics and patient-level information';


-- COMMAND ----------

COMMENT ON SCHEMA healthcare_lakehouse.clinical
IS 'Clinical diagnoses, medications, procedures and observations';

-- COMMAND ----------

COMMENT ON SCHEMA healthcare_lakehouse.utilization
IS 'Healthcare encounters, hospital utilization and organizations';

-- COMMAND ----------

COMMENT ON SCHEMA healthcare_lakehouse.analytics
IS 'Curated healthcare algorithms and analytical datasets';

-- COMMAND ----------

COMMENT ON SCHEMA healthcare_lakehouse.quality
IS 'Data quality checks, validation and reconciliation results';

-- COMMAND ----------

COMMENT ON SCHEMA healthcare_lakehouse.reporting
IS 'Validated reporting datasets and healthcare metrics';

-- COMMAND ----------

SELECT *
FROM healthcare_lakehouse.patient.patients
LIMIT 10;

-- COMMAND ----------

DESCRIBE TABLE
healthcare_lakehouse.patient.patients;

-- COMMAND ----------

SELECT COUNT(*) AS total_records
FROM healthcare_lakehouse.patient.patients;

-- COMMAND ----------

SELECT COUNT(DISTINCT id) AS unique_patients
FROM healthcare_lakehouse.patient.patients;

-- COMMAND ----------

DESCRIBE DETAIL
healthcare_lakehouse.patient.patients;

-- COMMAND ----------

DESCRIBE HISTORY
healthcare_lakehouse.patient.patients;