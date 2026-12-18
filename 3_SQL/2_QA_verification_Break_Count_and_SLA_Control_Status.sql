-- 1. Break Category, Severity & Reconciliation Summary
SELECT
    Break_Category,
    Break_Severity,
    Recon_Status,
    COUNT(*) AS Trade_Count,
    CAST(SUM(Abs_Amount_Diff) AS DECIMAL(18, 4)) AS Total_Abs_Variance
FROM dbo.vw_Trade_Break_Reconciliation
GROUP BY
    Break_Category,
    Break_Severity,
    Recon_Status
ORDER BY
    Trade_Count DESC;

-- 2. SLA Control & Settlement Aging Summary (For Page 2 KRI Verification)
SELECT
    SLA_Control_Status,
    Settlement_Aging_Bucket,
    COUNT(*) AS Trade_Count
FROM dbo.vw_Trade_Break_Reconciliation
GROUP BY
    SLA_Control_Status,
    Settlement_Aging_Bucket
ORDER BY
    Trade_Count DESC;

-- 3. Sample Open Breaks Blotter Check
SELECT TOP 20 *
FROM dbo.vw_Trade_Break_Reconciliation
WHERE Break_Category <> 'MATCHED';