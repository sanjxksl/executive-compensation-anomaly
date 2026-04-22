# Executive Compensation Anomaly Detection

A SQL-based analytical study of statistically anomalous executive compensation across North American public companies from 1990 to 2024, using Execucomp data, firm financials, and Tobin's Q as overlapping lenses.

---

## Overview

Executive pay has attracted sustained regulatory scrutiny and shareholder attention for decades, but identifying what genuinely constitutes an anomaly requires going beyond raw dollar figures. High absolute compensation in a sector where pay is structurally elevated is not the same kind of problem as outsized pay at a firm that is losing money and destroying value.

This project applies z-score normalization within industry and fiscal year groupings to flag compensation packages that deviate more than two standard deviations from the peer mean. Those flagged cases are then evaluated against firm-level financials and Tobin's Q to determine whether the outsized pay is accompanied by meaningful value creation, or is disconnected from any measurable performance signal.

The result is a ranked anomaly report at the executive level and a composite risk profile at the industry level that surfaces which sectors show persistent, structural misalignment between pay and performance.

---

## Data

All analysis runs on the **North American Stock Market 1990-2024 (v2.0)** SQLite database, sourced through [Wharton Research Data Services (WRDS)](https://wrds-www.wharton.edu/). Three tables are used:

| Table | Description |
|---|---|
| `Execucomp` | Executive-level compensation records, including total direct compensation (`tdc1`), industry classification, and fiscal year |
| `Fundamentals_Annual` | Annual firm financials: revenue, net income, EBITDA, and headcount |
| `Total_Q` | Tobin's Q ratios linked to firms via `gvkey` |

Compensation figures (`tdc1`) are reported in thousands of dollars, consistent with Execucomp's standard convention.

The database and all derived output files are governed by WRDS licensing terms and are not included in this repository. Access requires an active institutional WRDS subscription.

---

## Methodology

Detection proceeds in three stages.

**1. Benchmarking.** For each industry-year pair, compute the mean and population standard deviation of total compensation across all executives in Execucomp. Population standard deviation is used rather than the sample variant because the intent is to characterize the full observed distribution within each group, not to generalize to an unobserved population.

**2. Anomaly flagging.** Apply a z-score threshold of 2, flagging any executive whose compensation exceeds the industry mean by more than two standard deviations in a given year. This is the conventional cutoff for identifying statistical outliers.

**3. Contextualization.** Join anomalous records with firm financials and Tobin's Q. Tobin's Q is interpreted as follows: a ratio below 1 implies the market values the firm below its book assets (value destruction); a ratio above 2 suggests the market anticipates significant value creation beyond the existing asset base. A profitability flag derived from net income sign adds a second, more direct performance dimension.

**Composite Risk Score.** At the industry level, anomaly rate and average z-score are combined multiplicatively into a single composite risk score. This construction penalizes sectors that are simultaneously high on both dimensions. A sector with a high anomaly rate but mild z-scores will score lower than one with a consistent pattern of frequent, severe outliers. That distinction matters when the goal is to identify structural misalignment rather than statistical noise.

---

## Dashboard

![Dashboard Overview](dashboard/dashboard_overview.png)

**Anomaly Profile by Industry** plots each industry's anomaly rate against average z-score severity, with bubble size encoding composite risk. The negative correlation is intentional: high-frequency industries tend to produce milder individual outliers, while lower-frequency sectors often generate more extreme ones when anomalies do appear.

![Anomaly Profile by Industry](dashboard/anomaly_profile_by_industry.png)

**Top 20 Industries by Composite Risk Score** ranks sectors by the product of anomaly rate and average severity. Color encodes average severity independently, so the chart separates industries that score high primarily through frequency from those that score high through magnitude.

![Top 20 Industries by Composite Risk Score](dashboard/industry_risk_score.png)

**Anomaly Trends 1992-2024** tracks both total anomaly count (blue, left axis) and average z-score severity (red, right axis) over time. The divergence between the two series after 2007 is worth noting: anomaly volume increased substantially while average severity remained relatively stable, suggesting broader structural pay inflation rather than a concentration of extreme individual cases.

![Anomaly Trends 1992-2024](dashboard/anomaly_trends.png)

**High Severity Anomalies (z above 5)** surfaces the most extreme executive-year observations. Performance flag color distinguishes profitable firms from loss-making ones, making visible the cases where outsized compensation had no apparent earnings basis.

![High Severity Anomalies](dashboard/high_severity_anomalies.png)

---

## Repository Structure

```
executive-compensation-anomaly/
├── README.md
├── sql/
│   ├── views.sql               Base statistical views (run first)
│   ├── anomaly_detection.sql   Anomaly report with financial context
│   └── risk_profile.sql        Industry-level risk scoring and final outputs
├── data/                       Not included -- WRDS licensing restrictions apply
└── dashboard/
    ├── dashboard_overview.png
    ├── anomaly_profile_by_industry.png
    ├── industry_risk_score.png
    ├── anomaly_trends.png
    └── high_severity_anomalies.png
```

---

## How to Run

1. Open the `North American Stock Market 1990-2024 - v2.0.db` file in DB Browser for SQLite or any compatible client.
2. Execute the scripts in order:
   - `views.sql`
   - `anomaly_detection.sql`
   - `risk_profile.sql`
3. Export `anomaly_report` and `industry_risk_profile` as CSV and connect to Tableau or any visualization tool of choice.

---

## Notes

**Data access.** The database is sourced from Wharton Research Data Services (WRDS) and is not included in this repository. Reproducing the analysis requires an active institutional WRDS subscription. Derived output files (CSV, Excel) are also excluded under the same licensing terms.

**Source transparency.** Executive compensation data in Execucomp is compiled from SEC proxy filings (DEF 14A), which are public record. Individual figures visible in the dashboard reflect information that is publicly disclosed by the companies themselves.

**Compensation units.** All `tdc1` values are denominated in thousands of dollars, consistent with Execucomp's standard reporting convention.

**Standard deviation choice.** Population standard deviation is used throughout rather than the sample variant. The intent is to characterize the full observed distribution within each industry-year group, not to estimate a parameter for an unobserved population.

**Z-score threshold.** The z > 2 cutoff follows the conventional statistical definition of an outlier. This is a reasonable starting point, not a regulatory standard. Lowering the threshold to 1.5 roughly doubles the number of flagged observations; raising it to 3 isolates only the most extreme cases.

**Join methodology.** The join between `Execucomp` and `Fundamentals_Annual` relies on string matching of company names (`coname = conm`). Naming inconsistencies across the two datasets mean some executives flagged in `exec_anomalies` will not carry through to `anomaly_report`. Row counts between the two views will differ for this reason.

**Tobin's Q coverage.** Not all firms in `Execucomp` have a corresponding entry in `Total_Q`. Records without a match on `gvkey` and `fyear` are excluded from `anomaly_report`, which is a second source of attrition between the two views.
