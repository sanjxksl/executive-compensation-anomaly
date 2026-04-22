-- anomaly_detection.sql
-- Full anomaly report linking executive compensation outliers to firm
-- financials and market valuation signals.
-- Dependencies: views.sql (industry_stats, exec_anomalies), Fundamentals_Annual, Total_Q


-- anomaly_report
-- Enriches the compensation outliers from exec_anomalies with firm-level
-- financial data and Tobin's Q as a market efficiency signal.
--
-- Tobin's Q interpretation:
--   Q < 1   : Market values the firm below its book assets (value destruction)
--   Q 1-2   : Neutral, market broadly aligned with asset value
--   Q > 2   : Market anticipates value creation well beyond the asset base
--
-- Performance flag is derived from net income sign and is intentionally
-- simple: the goal is a quick first filter, not a full solvency assessment.
DROP VIEW IF EXISTS anomaly_report;
CREATE VIEW anomaly_report AS
SELECT
    a.coname,
    a.exec_fullname,
    a.titleann,
    a.fyear,
    a.inddesc,
    a.compensation,
    a.industry_avg,
    a.std_deviations_above,
    ROUND(f.sale, 2) AS revenue,
    ROUND(f.ni, 2) AS net_income,
    ROUND(f.ebitda, 2) AS ebitda,
    ROUND(f.emp, 2) AS employees,
    CASE
        WHEN f.ni > 0 THEN 'Profitable'
        WHEN f.ni < 0 THEN 'Loss Making'
        ELSE 'Breakeven'
    END AS performance_flag,
    ROUND(q.q_tot, 2) AS tobins_q,
    CASE
        WHEN q.q_tot < 1 THEN 'Destroying Value'
        WHEN q.q_tot BETWEEN 1 AND 2 THEN 'Neutral'
        WHEN q.q_tot > 2 THEN 'Creating Value'
    END AS market_signal
FROM exec_anomalies a
JOIN Fundamentals_Annual f ON a.coname = f.conm AND a.fyear = f.fyear
JOIN Total_Q q ON f.gvkey = q.gvkey AND f.fyear = q.fyear
ORDER BY a.std_deviations_above DESC;


-- Anomaly frequency by industry and fiscal year.
-- Identifies whether outlier compensation clusters in specific sectors
-- or time periods, which can point to structural rather than incidental causes.
SELECT
    inddesc,
    fyear,
    COUNT(*) AS anomaly_count,
    ROUND(AVG(std_deviations_above), 2) AS avg_severity,
    ROUND(AVG(compensation), 2) AS avg_anomalous_comp
FROM anomaly_report
GROUP BY inddesc, fyear
ORDER BY anomaly_count DESC;


-- Industry-level severity summary across all available fiscal years.
-- avg_z_score here is the average severity among anomalous observations only,
-- so it reflects how extreme outliers are within each sector, not how frequent.
SELECT
    inddesc,
    COUNT(*) AS total_anomaly_years,
    ROUND(AVG(anomaly_count), 1) AS avg_anomalies_per_year,
    ROUND(AVG(avg_severity), 2) AS avg_z_score,
    ROUND(AVG(avg_anomalous_comp), 0) AS avg_anomalous_comp
FROM (
    SELECT
        inddesc,
        fyear,
        COUNT(*) AS anomaly_count,
        ROUND(AVG(std_deviations_above), 2) AS avg_severity,
        ROUND(AVG(compensation), 2) AS avg_anomalous_comp
    FROM anomaly_report
    GROUP BY inddesc, fyear
)
GROUP BY inddesc
ORDER BY avg_z_score DESC;


-- Anomaly rate per industry: the proportion of executive-year observations
-- that cross the z > 2 threshold, normalized for variation in industry size.
-- This prevents large industries from dominating simply by volume.
SELECT
    e.inddesc,
    COUNT(*) AS total_exec_observations,
    SUM(CASE WHEN (e.tdc1 - s.avg_comp) / NULLIF(s.std_comp, 0) > 2 THEN 1 ELSE 0 END) AS anomaly_count,
    ROUND(
        100.0 * SUM(CASE WHEN (e.tdc1 - s.avg_comp) / NULLIF(s.std_comp, 0) > 2 THEN 1 ELSE 0 END) / COUNT(*),
        2
    ) AS anomaly_rate_pct,
    ROUND(AVG(CASE WHEN (e.tdc1 - s.avg_comp) / NULLIF(s.std_comp, 0) > 2
              THEN (e.tdc1 - s.avg_comp) / NULLIF(s.std_comp, 0) END), 2) AS avg_severity
FROM Execucomp e
JOIN industry_stats s ON e.inddesc = s.inddesc AND e.fyear = s.fyear
WHERE e.tdc1 IS NOT NULL
GROUP BY e.inddesc
ORDER BY anomaly_rate_pct DESC;
