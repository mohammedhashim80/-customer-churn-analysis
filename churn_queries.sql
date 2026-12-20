-- ============================================================
-- Customer Churn Analysis — SQL queries
-- Dataset: customer_data.csv (sample/practice dataset in this repo)
-- These queries assume the CSV is loaded into a table called
-- customer_data with the same column names as the CSV:
--
--   Customer_ID, Age, Tenure_Months, Monthly_Charges_AED,
--   Support_Calls, Contract_Type, Churned   (Churned: 1 = yes, 0 = no)
--
-- Example schema (PostgreSQL / standard SQL style):
--   CREATE TABLE customer_data (
--       Customer_ID         VARCHAR(20),
--       Age                 INTEGER,
--       Tenure_Months       INTEGER,
--       Monthly_Charges_AED DECIMAL(10,2),
--       Support_Calls       INTEGER,
--       Contract_Type       VARCHAR(30),
--       Churned             INTEGER
--   );
-- ============================================================

-- 1) Headline KPIs: customers, churned customers, overall churn rate
SELECT
    COUNT(*)                    AS customers,
    SUM(Churned)                AS churned_customers,
    AVG(Churned) * 100.0        AS churn_rate_pct
FROM customer_data;
-- AVG(Churned) works as a rate because Churned is only 0 or 1.

-- 2) Churned vs retained: average profile of each group
SELECT
    Churned,
    COUNT(*)                    AS customers,
    AVG(Age)                    AS avg_age,
    AVG(Tenure_Months)          AS avg_tenure_months,
    AVG(Monthly_Charges_AED)    AS avg_monthly_charges_aed,
    AVG(Support_Calls)          AS avg_support_calls
FROM customer_data
GROUP BY Churned
ORDER BY Churned;

-- 3) Churn rate by contract type
SELECT
    Contract_Type,
    COUNT(*)                    AS customers,
    SUM(Churned)                AS churned,
    AVG(Churned) * 100.0        AS churn_rate_pct
FROM customer_data
GROUP BY Contract_Type
ORDER BY churn_rate_pct DESC;

-- 4) Churn rate by tenure band (CASE creates the bands)
SELECT
    CASE
        WHEN Tenure_Months <= 6  THEN '1-6 months'
        WHEN Tenure_Months <= 12 THEN '7-12 months'
        WHEN Tenure_Months <= 24 THEN '13-24 months'
        ELSE '25+ months'
    END                         AS tenure_band,
    COUNT(*)                    AS customers,
    SUM(Churned)                AS churned,
    AVG(Churned) * 100.0        AS churn_rate_pct
FROM customer_data
GROUP BY tenure_band
ORDER BY MIN(Tenure_Months);

-- 5) Churn rate by monthly charge band
SELECT
    CASE
        WHEN Monthly_Charges_AED <= 50  THEN 'AED 50 or less'
        WHEN Monthly_Charges_AED <= 75  THEN 'AED 51-75'
        WHEN Monthly_Charges_AED <= 100 THEN 'AED 76-100'
        ELSE 'Over AED 100'
    END                         AS charge_band,
    COUNT(*)                    AS customers,
    SUM(Churned)                AS churned,
    AVG(Churned) * 100.0        AS churn_rate_pct
FROM customer_data
GROUP BY charge_band
ORDER BY MIN(Monthly_Charges_AED);

-- 6) Churn rate by support-call band
--    (in this dataset the pattern here is weak — see README)
SELECT
    CASE
        WHEN Support_Calls <= 1 THEN '0-1 calls'
        WHEN Support_Calls <= 3 THEN '2-3 calls'
        ELSE '4+ calls'
    END                         AS support_band,
    COUNT(*)                    AS customers,
    SUM(Churned)                AS churned,
    AVG(Churned) * 100.0        AS churn_rate_pct
FROM customer_data
GROUP BY support_band
ORDER BY MIN(Support_Calls);

-- 7) Rule-based risk segment, checked against actual churn
--    1 point each: tenure <= 12 months, month-to-month contract,
--    charges >= AED 80, support calls >= 4.
--    3-4 points = High, 2 = Medium, 0-1 = Low.
SELECT
    risk_segment,
    COUNT(*)                    AS customers,
    SUM(Churned)                AS churned,
    AVG(Churned) * 100.0        AS actual_churn_rate_pct
FROM (
    SELECT
        Churned,
        CASE
            WHEN (CASE WHEN Tenure_Months <= 12 THEN 1 ELSE 0 END
                + CASE WHEN Contract_Type = 'Month-to-Month' THEN 1 ELSE 0 END
                + CASE WHEN Monthly_Charges_AED >= 80 THEN 1 ELSE 0 END
                + CASE WHEN Support_Calls >= 4 THEN 1 ELSE 0 END) >= 3
                THEN 'High'
            WHEN (CASE WHEN Tenure_Months <= 12 THEN 1 ELSE 0 END
                + CASE WHEN Contract_Type = 'Month-to-Month' THEN 1 ELSE 0 END
                + CASE WHEN Monthly_Charges_AED >= 80 THEN 1 ELSE 0 END
                + CASE WHEN Support_Calls >= 4 THEN 1 ELSE 0 END) = 2
                THEN 'Medium'
            ELSE 'Low'
        END AS risk_segment
    FROM customer_data
) segmented
GROUP BY risk_segment
ORDER BY CASE risk_segment
    WHEN 'Low' THEN 1 WHEN 'Medium' THEN 2 WHEN 'High' THEN 3
END;

-- 8) High-risk customers still active (retention follow-up list)
--    Same rule as query 7, filtered to customers who have not churned.
SELECT
    Customer_ID, Age, Tenure_Months, Monthly_Charges_AED,
    Support_Calls, Contract_Type
FROM customer_data
WHERE Churned = 0
  AND (CASE WHEN Tenure_Months <= 12 THEN 1 ELSE 0 END
     + CASE WHEN Contract_Type = 'Month-to-Month' THEN 1 ELSE 0 END
     + CASE WHEN Monthly_Charges_AED >= 80 THEN 1 ELSE 0 END
     + CASE WHEN Support_Calls >= 4 THEN 1 ELSE 0 END) >= 3
ORDER BY Monthly_Charges_AED DESC;
