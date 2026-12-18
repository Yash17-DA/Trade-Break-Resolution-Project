# Middle Office Trade & Nostro Cash Reconciliation Monitor

An end-to-end financial reconciliation, break-resolution, and Key Risk Indicator (KRI) governance pipeline built with **Python**, **MS SQL Server (T-SQL)**, and **Microsoft Power BI**.

This project simulates a Middle Office / Securities Operations control environment—reconciling internal trade blotters against external Nostro/custodian statements across 1,500 institutional trades (`$1.30B` total absolute break variance) to classify root causes, quantify principal vs. operational exposure, and enforce T+1/T+2 settlement SLA governance.

---

## Business Problem & Domain Context

In Capital Markets and Middle Office operations, uninvestigated trade breaks create settlement fails, Nostro cash imbalances, regulatory capital charges, and SWIFT audit gaps. Analysts need a decoupled control layer that:
1. **Deduplicates and matches** internal trade records against external custodian confirmations without inflating break counts.
2. **Separates high-dollar principal risk** (unmatched internal trades, notional/price discrepancies) from **high-volume operational noise** (missing SWIFT references, settlement date mismatches).
3. **Tracks SLA aging and KRI thresholds** (`Target STP ≥ 95.0%`, `Max Settlement SLA: T+1`, `Escalation: > T+2 or Variance > $10K`).

---

## Architecture & Tech Stack

* **Data Generation & ETL (`Python` — Pandas, NumPy):** Generates realistic internal trade blotter and external Nostro/custodian datasets across counterparties (`Morgan Stanley`, `BNP Paribas`, `Barclays`, `Citi Prime`, `Goldman Sachs`, `J.P. Morgan`), currencies (`USD`, `EUR`, `JPY`, `GBP`), and asset classes (`IRS`, `US Treasury`, `FX Spot`, `Equity Swap`, `FX Forward`).
* **Reconciliation & Control Logic (`MS SQL Server` — T-SQL):**
  * View: `dbo.vw_Trade_Break_Reconciliation`
  * Implements `ROW_NUMBER()` CTE deduplication (`WHERE rn = 1`) prior to outer joins to prevent many-to-many cartesian inflation.
  * Classifies breaks (`MATCHED`, `AMOUNT_BREAK`, `SETTLEMENT_DATE_BREAK`, `UNMATCHED_INTERNAL`, `MISSING_SWIFT_REF`, `MISSING_SETTLEMENT_DATE`), assigns severity tiers (`HIGH`, `MEDIUM`, `LOW`, `NONE`), computes signed vs. absolute dollar variance, and flags SLA control statuses (`WITHIN_SLA`, `AT_RISK (T+1 to T+2)`, `BREACHED (>T+2)`, `BREACHED (>T+2 Escalation)`).
* **Executive & KRI Reporting (`Power BI Desktop` — DAX):**
  * Two-page Star-Schema-aligned reporting layer with filter-context-safe DAX measures, dynamic RAG conditional formatting, and interactive cross-filtering.

---

## Dashboard Overview

### Page 1: Executive Reconciliation Overview
Designed for Operations Managers and Team Leads to monitor daily Straight-Through Processing (STP) health and break distribution:
* **Executive KPI Strip:** `1.50K` Total Trades | `205` Open Breaks | `$1.30bn` Total Abs Variance | `110` High Severity Breaks | `86.33%` STP Match Rate %.
* **Break Root-Cause Breakdown:** Horizontal bar chart isolating `AMOUNT_BREAK` (75), `SETTLEMENT_DATE_BREAK` (50), `UNMATCHED_INTERNAL` (35), `MISSING_SWIFT_REF` (25), and `MISSING_SETTLEMENT_DATE` (20).
* **Counterparty Risk Concentration:** Clustered column chart comparing `HIGH`, `MEDIUM`, and `LOW` severity breaks across prime brokers and dealer counterparties.
* **Currency & Asset Class Exposure:** Donut chart by currency (`USD` 42.44%, `EUR` 24.88%, `JPY` 17.07%, `GBP` 15.61%) paired with instrument-level break counts.
* **Interactive Slicers:** Date range slider (`Trade_Date`) plus dropdown filters for `Break Severity`, `Counterparty`, `Currency`, and `Instrument Type`.

![Executive Reconciliation Overview](5_Images/Pg1_Executive_Reconciliation_Overview.png)

---

### Page 2: Regulatory & KRI Control Summary
Designed for Risk Governance, Regulatory Reporting, and Escalation Management:
* **KRI Governance Header (with RAG Thresholds):**
  * **KRI Exception Rate % (`13.67%`):** Conditional RAG formatting triggers Red (`> 10%`), Amber (`5%–10%`), and Green (`< 5%`) against the `95.0%` STP target.
  * **High Severity Exposure (`$1.30bn`)** & **Net Signed Variance (`$1.30bn`):** Tracks directional Nostro cash imbalance (internal book vs. external statement).
  * **SWIFT Control Exceptions (`25`)** & **SLA Breach Count (`85`):** Highlights messaging audit trail gaps and T+2 settlement cutoff violations.
* **Root-Cause & Financial Materiality Matrix:** Cross-tabulates `Break_Category` against `Break_Severity` (`HIGH`, `MEDIUM`, `LOW`), demonstrating that `HIGH` severity holds `$1.30B` in capital exposure (`UNMATCHED_INTERNAL` and `AMOUNT_BREAK`), whereas `MEDIUM` and `LOW` represent `$0` principal variance operational exceptions.
* **SLA Exception Aging & Counterparty Table:** Filters out compliant `WITHIN_SLA` trades to isolate `BREACHED (>T+2 Escalation)`, `BREACHED (>T+2)`, and `AT_RISK (T+1 to T+2)` items by counterparty.
* **Month-over-Month KRI Trend:** Combo chart tracking Open Breaks and KRI Exception Rate improvement from October (`115` breaks / `14.94%`) to November (`90` breaks / `12.33%`).

![Regulatory & KRI Control Summary](5_Images/Pg2_Regulatory_Control_Summary.png)

---

## Key Analytical Insights

* **Materiality Separation:** Out of `205` open breaks, `110` (`53.7%`) are High Severity, accounting for virtually 100% (`$1.30B`) of total dollar variance—driven primarily by `35` `UNMATCHED_INTERNAL` trades (`$1.299B`) and `75` `AMOUNT_BREAK` discrepancies (`$460.3K`).
* **Operational Control Hygiene:** The remaining `95` breaks (`SETTLEMENT_DATE_BREAK`, `MISSING_SWIFT_REF`, `MISSING_SETTLEMENT_DATE`) carry `$0` principal variance but drive `25` SWIFT audit gaps and `50` standard T+2 SLA breaches.
* **Control Improvement Trend:** KRI Exception Rate improved by **261 bps** month-over-month, dropping from `14.94%` in October to `12.33%` in November.

---
## Repository Structure

```text
├── 1_Data/                                 # Raw and Clean internal trade blotter & external Nostro datasets
│   ├── Clean/
│   │   ├── external_nostro_clean.csv
│   │   └── internal_ledger_clean.csv
│   ├── Raw/
│   │   ├── external_nostro_raw.csv
│   │   └── internal_ledger_raw.csv
├── 2_Python_Notebook/                      # Python data standardization & cleaning notebook
│   └── clean_recon_data.ipynb
├── 3. SQL/                                 # MS SQL Server (T-SQL) reconciliation view & KRI audit scripts
│   ├── 1_Trade_Break_Reconciliation_View.sql
│   └── 2_QA_verification_Break_Count_and_SLA_Control_Status.sql
│   └── 3_Duplicate_Trade_ID_Verification.sql
│   └── Break Count.csv                     # Output of SQL Query- 2_QA_verification_Break_Count_and_SLA_Control_Status.sql
│   └── SLA Control Status.csv              # Output of SQL Query- 2_QA_verification_Break_Count_and_SLA_Control_Status.sql
│   └── vw_Trade_Break_Reconciliation.csv   # Output of SQL Query- 1_Trade_Break_Reconciliation_View.sql
├── 4_Power_BI_Dashboard/                   # Interactive Power BI Desktop (.pbix) dashboard
│   └── Middle Office Operations.pbix
├── 5_Images/                               # Dashboard screenshots
│   ├── Pg1_Executive_Reconciliation_Overview.png
│   └── Pg2_Regulatory_Control_Summary.png
└── 6. README.md                            # Project overview, metrics, architecture.