CREATE OR ALTER VIEW dbo.vw_Trade_Break_Reconciliation
AS
WITH Internal_Ranked AS (
    SELECT
        UPPER(LTRIM(RTRIM(Trade_ID))) AS Trade_ID,
        NULLIF(UPPER(LTRIM(RTRIM(SWIFT_Ref))), '') AS SWIFT_Ref,
        LTRIM(RTRIM(Counterparty)) AS Counterparty,
        LTRIM(RTRIM(Instrument_Type)) AS Instrument_Type,
        Trade_Date,
        Settlement_Date,
        UPPER(LTRIM(RTRIM(Currency))) AS Currency,
        CAST(Internal_Amount AS DECIMAL(18, 4)) AS Internal_Amount,
        LTRIM(RTRIM(Internal_Status)) AS Internal_Status,
        ISNULL(Is_Exact_Duplicate, 0) AS Is_Exact_Duplicate,
        Source_System,
        ROW_NUMBER() OVER (
            PARTITION BY UPPER(LTRIM(RTRIM(Trade_ID)))
            ORDER BY ISNULL(Is_Exact_Duplicate, 0) ASC, Settlement_Date DESC, Trade_Date DESC
        ) AS rn
    FROM dbo.internal_ledger_clean
    WHERE Trade_ID IS NOT NULL
      AND LTRIM(RTRIM(Trade_ID)) <> ''
),
External_Ranked AS (
    SELECT
        UPPER(LTRIM(RTRIM(Trade_ID))) AS Trade_ID,
        NULLIF(UPPER(LTRIM(RTRIM(SWIFT_Ref))), '') AS SWIFT_Ref,
        LTRIM(RTRIM(Counterparty)) AS Counterparty,
        LTRIM(RTRIM(Instrument_Type)) AS Instrument_Type,
        Trade_Date,
        Value_Date,
        UPPER(LTRIM(RTRIM(Currency))) AS Currency,
        CAST(Counterparty_Amount AS DECIMAL(18, 4)) AS Counterparty_Amount,
        LTRIM(RTRIM(Ext_Status)) AS Ext_Status,
        ISNULL(Is_Exact_Duplicate, 0) AS Is_Exact_Duplicate,
        Source_System,
        ROW_NUMBER() OVER (
            PARTITION BY UPPER(LTRIM(RTRIM(Trade_ID)))
            ORDER BY ISNULL(Is_Exact_Duplicate, 0) ASC, Value_Date DESC, Trade_Date DESC
        ) AS rn
    FROM dbo.external_nostro_clean
    WHERE Trade_ID IS NOT NULL
      AND LTRIM(RTRIM(Trade_ID)) <> ''
),
Joined_Trades AS (
    SELECT
        COALESCE(i.Trade_ID, e.Trade_ID) AS Trade_ID,
        COALESCE(i.SWIFT_Ref, e.SWIFT_Ref) AS SWIFT_Ref,
        i.SWIFT_Ref AS Internal_SWIFT_Ref,
        e.SWIFT_Ref AS External_SWIFT_Ref,
        COALESCE(i.Counterparty, e.Counterparty) AS Counterparty,
        COALESCE(i.Instrument_Type, e.Instrument_Type) AS Instrument_Type,
        COALESCE(i.Currency, e.Currency) AS Currency,
        COALESCE(i.Trade_Date, e.Trade_Date) AS Trade_Date,
        i.Settlement_Date AS Internal_Settlement_Date,
        e.Value_Date AS External_Value_Date,
        CAST(i.Internal_Amount AS DECIMAL(18, 4)) AS Internal_Amount,
        CAST(e.Counterparty_Amount AS DECIMAL(18, 4)) AS External_Amount,
        CAST(
            ISNULL(i.Internal_Amount, 0) - ISNULL(e.Counterparty_Amount, 0)
            AS DECIMAL(18, 4)
        ) AS Signed_Amount_Diff,
        CAST(
            ABS(ISNULL(i.Internal_Amount, 0) - ISNULL(e.Counterparty_Amount, 0))
            AS DECIMAL(18, 4)
        ) AS Abs_Amount_Diff,
        DATEDIFF(DAY, i.Settlement_Date, e.Value_Date) AS Settlement_Date_Diff_Days,
        DATEDIFF(DAY, COALESCE(i.Trade_Date, e.Trade_Date), e.Value_Date) AS Trade_To_Value_Lag_Days,
        i.Internal_Status,
        e.Ext_Status,
        ISNULL(i.Is_Exact_Duplicate, 0) AS Internal_Is_Duplicate,
        ISNULL(e.Is_Exact_Duplicate, 0) AS External_Is_Duplicate,
        CASE
            WHEN i.Trade_ID IS NOT NULL AND e.Trade_ID IS NULL THEN 1
            ELSE 0
        END AS Is_Unmatched_Internal,
        CASE
            WHEN i.Trade_ID IS NULL AND e.Trade_ID IS NOT NULL THEN 1
            ELSE 0
        END AS Is_Unmatched_External
    FROM (
        SELECT *
        FROM Internal_Ranked
        WHERE rn = 1
    ) i
    FULL OUTER JOIN (
        SELECT *
        FROM External_Ranked
        WHERE rn = 1
    ) e
        ON i.Trade_ID = e.Trade_ID
)
SELECT
    Trade_ID,
    SWIFT_Ref,
    Internal_SWIFT_Ref,
    External_SWIFT_Ref,
    Counterparty,
    Instrument_Type,
    Currency,
    Trade_Date,
    Internal_Settlement_Date,
    External_Value_Date,
    Internal_Amount,
    External_Amount,
    Signed_Amount_Diff,
    Abs_Amount_Diff,
    Settlement_Date_Diff_Days,
    Trade_To_Value_Lag_Days,
    Internal_Status,
    Ext_Status,
    Internal_Is_Duplicate,
    External_Is_Duplicate,
    Is_Unmatched_Internal,
    Is_Unmatched_External,
    CASE
        WHEN Is_Unmatched_Internal = 1 THEN 'UNMATCHED_INTERNAL'
        WHEN Is_Unmatched_External = 1 THEN 'UNMATCHED_EXTERNAL'
        WHEN Abs_Amount_Diff > CAST(0.0000 AS DECIMAL(18, 4))
             AND (Internal_Settlement_Date <> External_Value_Date
                  OR Internal_Settlement_Date IS NULL
                  OR External_Value_Date IS NULL) THEN 'AMOUNT_AND_SETTLEMENT_BREAK'
        WHEN Abs_Amount_Diff > CAST(0.0000 AS DECIMAL(18, 4)) THEN 'AMOUNT_BREAK'
        WHEN Internal_Settlement_Date IS NULL OR External_Value_Date IS NULL THEN 'MISSING_SETTLEMENT_DATE'
        WHEN Internal_Settlement_Date <> External_Value_Date THEN 'SETTLEMENT_DATE_BREAK'
        WHEN Internal_SWIFT_Ref IS NULL OR External_SWIFT_Ref IS NULL THEN 'MISSING_SWIFT_REF'
        WHEN Internal_Is_Duplicate = 1 OR External_Is_Duplicate = 1 THEN 'DUPLICATE_BREAK'
        ELSE 'MATCHED'
    END AS Break_Category,
    CASE
        WHEN Is_Unmatched_Internal = 1 OR Is_Unmatched_External = 1 THEN 'HIGH'
        WHEN Abs_Amount_Diff > CAST(0.0000 AS DECIMAL(18, 4)) THEN 'HIGH'
        WHEN Internal_Settlement_Date IS NULL
             OR External_Value_Date IS NULL
             OR Internal_Settlement_Date <> External_Value_Date THEN 'MEDIUM'
        WHEN Internal_SWIFT_Ref IS NULL
             OR External_SWIFT_Ref IS NULL
             OR Internal_Is_Duplicate = 1
             OR External_Is_Duplicate = 1 THEN 'LOW'
        ELSE 'NONE'
    END AS Break_Severity,
    CASE
        WHEN Is_Unmatched_Internal = 1 OR Is_Unmatched_External = 1 THEN 'BREAK'
        WHEN Abs_Amount_Diff > CAST(0.0000 AS DECIMAL(18, 4)) THEN 'BREAK'
        WHEN Internal_Settlement_Date IS NULL
             OR External_Value_Date IS NULL
             OR Internal_Settlement_Date <> External_Value_Date THEN 'BREAK'
        WHEN Internal_SWIFT_Ref IS NULL
             OR External_SWIFT_Ref IS NULL
             OR Internal_Is_Duplicate = 1
             OR External_Is_Duplicate = 1 THEN 'EXCEPTION_REVIEW'
        ELSE 'RECONCILED'
    END AS Recon_Status,
    CASE
        WHEN Is_Unmatched_Internal = 1 OR Is_Unmatched_External = 1 THEN 'BREACHED (>T+2 Escalation)'
        WHEN ABS(ISNULL(Settlement_Date_Diff_Days, 0)) > 2 OR ISNULL(Trade_To_Value_Lag_Days, 0) > 2 THEN 'BREACHED (>T+2)'
        WHEN ABS(ISNULL(Settlement_Date_Diff_Days, 0)) BETWEEN 1 AND 2 OR ISNULL(Trade_To_Value_Lag_Days, 0) = 2 THEN 'AT_RISK (T+1 to T+2)'
        ELSE 'WITHIN_SLA (T+0/T+1)'
    END AS SLA_Control_Status,
    CASE
        WHEN Is_Unmatched_Internal = 1 OR Is_Unmatched_External = 1 THEN '3+ Days (Unsettled/Open)'
        WHEN ABS(ISNULL(Settlement_Date_Diff_Days, 0)) >= 3 THEN '3+ Days'
        WHEN ABS(ISNULL(Settlement_Date_Diff_Days, 0)) = 2 THEN '2 Days'
        WHEN ABS(ISNULL(Settlement_Date_Diff_Days, 0)) = 1 THEN '1 Day'
        ELSE '0 Days (On Time)'
    END AS Settlement_Aging_Bucket
FROM Joined_Trades;
GO