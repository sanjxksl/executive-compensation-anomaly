-- risk_profile.sql
-- Industry-level risk scoring based on anomaly prevalence and severity.
-- Dependencies: views.sql (industry_stats), anomaly_detection.sql (anomaly_report), Execucomp


-- industry_risk_profile
-- Collapses individual anomaly observations into a sector-level composite
-- risk score defined as: anomaly_rate_pct * avg_severity.
--
-- The composite score penalizes industries that are high on both dimensions
-- simultaneously. A sector with a high anomaly rate but mild z-scores (or
-- the inverse) will score lower than one with a consistent pattern of
-- frequent, severe outliers. That distinction matters when prioritizing
-- which industries warrant closer regulatory or governance attention.
DROP VIEW IF EXISTS industry_risk_profile;
CREATE VIEW industry_risk_profile AS
SELECT
    inddesc,
    total_exec_observations,
    anomaly_count,
    anomaly_rate_pct,
    avg_severity,
    ROUND(anomaly_rate_pct * avg_severity, 2) AS composite_risk_score
FROM (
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
)
ORDER BY composite_risk_score DESC;


-- Final output queries.

SELECT * FROM industry_risk_profile;

SELECT * FROM anomaly_report;

-- Year-over-year anomaly trend: useful for spotting macroeconomic periods
-- (e.g., late 1990s tech boom, post-2008 recovery) where outlier pay spiked.
SELECT
    fyear,
    COUNT(*) AS anomaly_count,
    ROUND(AVG(std_deviations_above), 2) AS avg_severity
FROM anomaly_report
GROUP BY fyear
ORDER BY fyear;

-- Anomaly breakdown by industry and fiscal year.
SELECT
    inddesc,
    fyear,
    COUNT(*) AS anomaly_count,
    ROUND(AVG(std_deviations_above), 2) AS avg_severity
FROM anomaly_report
GROUP BY inddesc, fyear
ORDER BY inddesc, fyear;
