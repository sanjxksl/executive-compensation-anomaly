-- views.sql
-- Base statistical views for executive compensation anomaly detection.
-- Run this before anomaly_detection.sql and risk_profile.sql.
-- Dependencies: Execucomp


-- Initial exploration (kept for reference, not needed after schema is known).
-- SELECT * FROM Fundamentals_Annual LIMIT 10;
-- SELECT * FROM Total_Q LIMIT 10;
-- SELECT * FROM Execucomp LIMIT 10;
-- PRAGMA table_info(Execucomp);


-- industry_stats
-- Computes the mean and population standard deviation of total direct
-- compensation (tdc1) for each industry-year pair. These statistics serve
-- as the reference distribution for z-score normalization downstream.
-- Population standard deviation is used here rather than the sample variant
-- because the intent is to characterize the full observed distribution within
-- each group, not to generalize to an unobserved population.
DROP VIEW IF EXISTS industry_stats;
CREATE VIEW industry_stats AS
SELECT
    inddesc,
    fyear,
    AVG(tdc1) AS avg_comp,
    SQRT(AVG((tdc1 - avg_sub.avg_tdc1) * (tdc1 - avg_sub.avg_tdc1))) AS std_comp
FROM Execucomp
JOIN (
    SELECT inddesc, fyear, AVG(tdc1) AS avg_tdc1
    FROM Execucomp
    GROUP BY inddesc, fyear
) avg_sub USING (inddesc, fyear)
WHERE tdc1 IS NOT NULL
GROUP BY inddesc, fyear;


-- exec_anomalies
-- Flags executive-year observations where total compensation exceeds the
-- industry mean by more than two standard deviations, the conventional
-- threshold for identifying statistical outliers. NULLIF guards against
-- division by zero in industries with no meaningful spread.
DROP VIEW IF EXISTS exec_anomalies;
CREATE VIEW exec_anomalies AS
SELECT
    e.coname,
    e.exec_fullname,
    e.titleann,
    e.fyear,
    e.inddesc,
    ROUND(e.tdc1, 2) AS compensation,
    ROUND(s.avg_comp, 2) AS industry_avg,
    ROUND((e.tdc1 - s.avg_comp) / NULLIF(s.std_comp, 0), 2) AS std_deviations_above
FROM Execucomp e
JOIN industry_stats s ON e.inddesc = s.inddesc AND e.fyear = s.fyear
WHERE e.tdc1 IS NOT NULL
    AND (e.tdc1 - s.avg_comp) / NULLIF(s.std_comp, 0) > 2
ORDER BY std_deviations_above DESC;
