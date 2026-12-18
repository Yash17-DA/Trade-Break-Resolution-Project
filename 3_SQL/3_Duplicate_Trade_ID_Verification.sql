SELECT
    Trade_ID,
    SWIFT_Ref,
    Internal_SWIFT_Ref,
    External_SWIFT_Ref,
    Internal_Amount,
    External_Amount,
    Break_Category,
    Break_Severity
FROM dbo.vw_Trade_Break_Reconciliation
WHERE SWIFT_Ref IN (
    SELECT SWIFT_Ref
    FROM dbo.vw_Trade_Break_Reconciliation
    WHERE SWIFT_Ref IS NOT NULL
    GROUP BY SWIFT_Ref
    HAVING COUNT(*) > 1
)
ORDER BY SWIFT_Ref, Trade_ID;