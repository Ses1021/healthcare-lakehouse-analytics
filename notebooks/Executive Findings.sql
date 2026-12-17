-- Databricks notebook source
Healthcare Lakehouse Analytics Project

**Author:** Se Seung Oh  
**Platform:** Databricks  
**Data Source:** Synthea Synthetic Healthcare Data

Executive Summary

Developed an end-to-end healthcare analytics solution within Databricks using a domain-based lakehouse architecture. The project demonstrates healthcare data exploration, advanced SQL, algorithm development, data quality validation, population health analytics, reporting feasibility assessment, and interactive dashboard development.

Project Scope

- Eight integrated healthcare datasets
- 1,163 unique patients
- 61,459 healthcare encounters
- Six domain-based schemas
- Two versions of a hospital readmission algorithm
- Ten controlled algorithm validation scenarios
- Four interactive dashboard pages

Key Findings

Healthcare Utilization

- 61,459 total healthcare encounters
- 1,728 inpatient admissions
- 2,168 emergency encounters
- 20,124 ambulatory encounters
- 10,837 outpatient encounters

Population Health

- 344 patients with selected chronic conditions
- 29.58% recorded chronic disease prevalence
- 54 patients with multiple selected chronic conditions
- 341 patients with recorded prediabetes
- 291 patients with recorded prediabetes without matching recorded type 2 diabetes diagnoses

Algorithm Improvement

The initial readmission algorithm was evaluated and refined to address overlapping encounters and incomplete observation periods.

Version 2 identified four previously missed qualifying readmissions, excluded eight discharges with insufficient estimated follow-up, and eliminated overlapping admission selections.

The refined algorithm identified 452 qualifying readmissions across 1,720 eligible discharges, resulting in a readmission rate of 26.28%.

Data Quality and Validation

- 100% encounter retention under implemented cleaning rules
- 100% pass rate across six recorded data quality checks
- 100% pass rate across ten controlled algorithm test scenarios
- Zero discrepancies across three aggregate reporting reconciliation checks

Business Recommendations

- Establish standardized healthcare reporting definitions.
- Implement recurring data quality monitoring.
- Expand clinically validated chronic disease code sets.
- Investigate same-day admissions and potential hospital transfers.
- Improve patient-level observation coverage.
- Support preventive healthcare reporting and population segmentation.

Limitations

This project utilizes synthetic healthcare data and preliminary analytical definitions. The readmission algorithm is an educational measure and does not represent an official CMS quality measure. Successful structural validation does not establish clinical accuracy.

Conclusion

The project demonstrates the ability to transform healthcare datasets into reusable analytical models, validated reporting datasets, and actionable stakeholder insights using Databricks SQL and native AI/BI dashboards.