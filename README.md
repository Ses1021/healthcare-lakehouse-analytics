# healthcare-lakehouse-analytics
End-to-end healthcare analytics, data quality, and algorithm validation using Databricks SQL, Delta Lake, Unity Catalog, and AI/BI dashboards.
# Healthcare Lakehouse Analytics

## About the Project

I created this project to strengthen my healthcare data
analysis skills and gain hands-on experience with Databricks.

My goal was to build a healthcare lakehouse from scratch,
explore multiple datasets, answer healthcare-related business
questions, and develop reliable reporting metrics using SQL.

One of my main areas of focus was understanding how data
quality and algorithm logic can affect reporting results.

## Tools Used

- Databricks
- SQL
- Delta Lake
- Unity Catalog
- Databricks AI/BI Dashboards
- Synthea synthetic healthcare data

## Dataset Overview

The project includes eight healthcare datasets covering
1,163 patients and 61,459 encounter records.

I organized the lakehouse into six schemas based on their
purpose:

| Schema | Purpose |
|---|---|
| Patient | Patient demographics |
| Clinical | Conditions, medications, procedures, and observations |
| Utilization | Encounters, organizations, and providers |
| Analytics | Cohorts, algorithms, and analytical views |
| Quality | Data quality checks and algorithm testing |
| Reporting | Datasets used for dashboard development |

## Hospital Readmission Analysis

One of the main challenges I worked on was developing and
validating a 30-day hospital readmission algorithm.

My initial approach used the LEAD() window function to
identify a patient's next inpatient admission.

After reviewing the results, I noticed that overlapping
encounters could cause the algorithm to miss qualifying
readmissions. I also identified discharges that did not
have sufficient estimated follow-up time.

To address these issues, I developed a second version using
conditional self-joins and revised eligibility rules.

### Algorithm Results

| Metric | Version 1 | Version 2 |
|---|---:|---:|
| Reporting denominator | 1,728 | 1,720 |
| Readmissions | 449 | 452 |
| Readmission rate | 25.98% | 26.28% |
| Overlapping selections | 118 | 0 |
| Excluded discharges | 0 | 8 |

The revised algorithm identified four previously missed
qualifying readmissions and excluded one previously flagged
readmission because of insufficient estimated follow-up.

I also created ten controlled test scenarios to evaluate
the revised logic. All ten tests passed.

## Population Health Analysis

I explored clinical conditions and patient demographics
to better understand chronic disease burden and potential
reporting opportunities.

During data exploration, I found additional diagnosis codes
that were missing from my initial chronic disease reference
table. I expanded the original five-code reference table
to fourteen codes based on the available data.

Some of my findings include:

- 344 patients with at least one selected chronic condition
- 29.58% recorded prevalence of selected chronic conditions
- 54 patients with multiple selected chronic conditions
- 341 patients with recorded prediabetes
- 291 prediabetes patients without recorded type 2 diabetes

The prediabetes analysis helped identify a population that
could be explored further for preventive care reporting.

## Data Quality and Validation

Before developing my reports, I performed several data
quality checks, including:

- Missing patient and encounter identifiers
- Duplicate records
- Invalid admission and discharge dates
- Missing or unmatched patient references
- Consistency between clinical and encounter records

I also reconciled my reporting datasets against the
underlying data to confirm that patient and encounter
counts remained consistent.

### Validation Results

- 61,459 encounter records retained after cleaning
- 6 out of 6 recorded data quality checks passed
- 10 out of 10 controlled algorithm tests passed
- Zero discrepancies across three aggregate reconciliation checks

## Dashboards

I created four dashboards in Databricks to present my
findings and make the results easier to understand.

## What I Learned

The biggest takeaway from this project was that clean data
does not necessarily mean an algorithm is correct.

Although my recorded data quality checks passed, reviewing
the underlying readmission logic revealed opportunities
to improve the algorithm.

This project also helped me become more comfortable with
Databricks, complex SQL queries, healthcare dataset
relationships, reporting requirements, and communicating
technical findings.

## Future Improvements

- Investigate same-day admissions and potential transfers.
- Improve patient-level observation coverage.
- Expand and validate chronic disease code sets.
- Automate recurring data quality checks.
- Develop additional healthcare reporting use cases.

## Data Source and Limitations

All data used in this project is synthetic and was obtained
from Synthea.

https://synthea.mitre.org/downloads

No actual patient information or employer data was used.

The readmission algorithm was developed for educational
purposes and does not represent an official CMS quality
measure.

## Author

Se Seung Oh
