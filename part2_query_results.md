# Part 2 — Customer Retention Analysis: Query Results & Business Answers

Executed against [`cloud_kitchen.db`](cloud_kitchen.db) (SQLite `3.45.1`) via [`run_part2_analysis.py`](run_part2_analysis.py). Every query output table is also exported as CSV in [`part2_outputs/`](part2_outputs/).

---

## Methodology & Definitions

- **Qualifying orders:** `order_status = 'Completed'` only (1,903 completed orders, net revenue `1,645,224.73`, across **558** purchasing customers). Cancelled (182) and refunded (62) orders are excluded from retention calculations.
- **Reference date (`as_of_date`):** Dynamic `MAX(order_date)` of completed orders = **`2026-12-20`** (90-day churn cutoff = **`2026-09-21`**).
- **Churn definition:** A purchasing customer is **Churned** if they have **no completed order in the last 90 days** (`days_since_last_order > 90`). The **42** registered accounts with zero completed orders are disclosed separately as *Never Purchased* so post-purchase churn reflects actual buyer attrition.
- **Repeat buyer definition:** Customers with **2 or more** completed orders (`COUNT(order_id) >= 2`).
- **Cohort definition:** Month of a customer's **first completed order** (`YYYY-MM`). Aggregate retention curves (`M0`–`M6`) weight only **mature/eligible cohorts** that have had at least `k` months of observation as of `2026-12-20`.
- **Small tail cohorts note:** Because customer signups end on `2026-10-30`, the `2026-11` (`n = 9`) and `2026-12` (`n = 2`) cohorts represent late first-time buyers only; treat them as directional.

---

## Executive Snapshot

| Metric | Network Value | Key Segment Finding |
|---|---|---|
| Purchasing customers | **558** (600 registered; 42 never purchased) | South largest base (**188** buyers); East smallest (**94**) |
| **90-Day Churn Rate** | **69.53%** (388 churned / 558 buyers) | Highest: **North (77.61%)** & **Individual (78.39%)**; Lowest: **South (64.36%)** & **Subscription (54.81%)** |
| Churned historical revenue | **874,832.24** | **Corporate** accounts represent **61.0%** (`533,963.42`) of churned historical revenue |
| **Repeat Purchase Rate** | **65.59%** (366 repeat / 558 buyers) | **Subscription (82.96%)** > **Corporate (78.76%)** > **Individual (53.23%)** |
| Repeat revenue share | **92.25%** (`1,517,740.42`) | Top region: **South (71.28% repeat, 94.90% revenue share)** |
| Avg orders / inter-order gap | **3.41 orders** · **21.9 days** | **Subscription:** **5.78 orders**, **13.1 days**; **Individual:** **2.08 orders**, **29.8 days** |
| Mature cohort M1 → M3 → M6 | **Subscription:** 56.7% → 28.7% → 17.3% | **Individual** drops sharply to **1.0%** by M6 |

---

## 1. Customer Churn Analysis (`sql/05_churn_analysis.sql`)

### 1.1 Overall 90-Day Churn Summary (`churn_01_overall_summary`)
*Business answer:* As of `2026-12-20`, **388 of 558** purchasing customers (**69.53%**) have not placed a completed order since before `2026-09-21`. Another **51** customers (**9.14%**) sit in the `61–90` day **At Risk** window—immediate candidates for win-back offers before they tip into churn.

| as_of_date | churn_cutoff_date | total_registered_customers | never_purchased_customers | purchasing_customers | churned_customers | at_risk_customers | active_customers | churn_rate_pct | churned_historical_revenue |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-12-20 | 2026-09-21 | 600 | 42 | 558 | 388 | 51 | 119 | 69.53 | 874832.24 |

### 1.2 Churn Rate by Region (`churn_02_by_region`)
*Business answer:* **North** has the highest churn rate (**77.61%**), **13.25 percentage points** worse than best-performing **South (64.36%)**. South still holds the largest churned revenue pool (`306,869.86`) because it has the largest buyer base.

| region_name | purchasing_customers | churned_customers | at_risk_customers | active_customers | never_purchased | churn_rate_pct | avg_days_inactive_churned | churned_hist_revenue | churn_rate_rank |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| North | 134 | 104 | 9 | 21 | 12 | 77.61 | 204.3 | 239044.24 | 1 |
| West | 142 | 100 | 14 | 28 | 11 | 70.42 | 210.3 | 206893.81 | 2 |
| East | 94 | 63 | 12 | 19 | 9 | 67.02 | 221.9 | 122024.33 | 3 |
| South | 188 | 121 | 16 | 51 | 10 | 64.36 | 215.4 | 306869.86 | 4 |

### 1.3 Churn Rate by Customer Type (`churn_03_by_customer_type`)
*Business answer:* **Individual** buyers churn fastest (**78.39%**), whereas **Subscription** accounts churn least (**54.81%**). However, **Corporate** accounts represent the biggest financial risk: just **71** churned Corporate accounts represent **533,963.42** in historical net revenue—over **2.4×** the revenue of the 243 churned Individual buyers.

| customer_type | purchasing_customers | churned_customers | at_risk_customers | active_customers | never_purchased | churn_rate_pct | avg_days_inactive_churned | churned_hist_revenue |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Individual | 310 | 243 | 28 | 39 | 31 | 78.39 | 216.8 | 216410.74 |
| Corporate | 113 | 71 | 8 | 34 | 7 | 62.83 | 197.3 | 533963.42 |
| Subscription | 135 | 74 | 15 | 46 | 4 | 54.81 | 211.1 | 124458.08 |

### 1.4 Churn Rate Cross-Segmented: Region × Customer Type (`churn_04_by_region_and_type`)
*Business answer:* **West Individual (84.81%)** and **North Individual (81.69%)** show the highest percentage churn, while **South Subscription (46.94%)** is the most stable segment. For revenue recovery, **South Corporate (`197,009.20`)** and **North Corporate (`151,561.66`)** should be prioritized for account-manager outreach.

| region_name | customer_type | purchasing_customers | churned_customers | active_or_at_risk | churn_rate_pct | churned_hist_revenue | risk_rank |
| --- | --- | --- | --- | --- | --- | --- | --- |
| West | Individual | 79 | 67 | 12 | 84.81 | 61978.26 | 1 |
| North | Individual | 71 | 58 | 13 | 81.69 | 55629.26 | 2 |
| East | Individual | 50 | 39 | 11 | 78.0 | 31252.45 | 3 |
| North | Subscription | 30 | 22 | 8 | 73.33 | 31853.32 | 4 |
| North | Corporate | 33 | 24 | 9 | 72.73 | 151561.66 | 5 |
| South | Individual | 110 | 79 | 31 | 71.82 | 67550.77 | 6 |
| South | Corporate | 29 | 19 | 10 | 65.52 | 197009.2 | 7 |
| West | Corporate | 29 | 16 | 13 | 55.17 | 115097.69 | 8 |
| East | Corporate | 22 | 12 | 10 | 54.55 | 70294.87 | 9 |
| East | Subscription | 22 | 12 | 10 | 54.55 | 20477.01 | 9 |
| West | Subscription | 34 | 17 | 17 | 50.0 | 29817.86 | 11 |
| South | Subscription | 49 | 23 | 26 | 46.94 | 42309.89 | 12 |

### 1.5 Inactivity Recency Buckets (`churn_05_inactivity_buckets`)
*Business answer:* Over half of all purchasing customers (**53.58%**) have been inactive for **151+ days** (long-term dormant), while **89** customers (**15.95%**) are *recently churned* (`91–150 days`)—the best pool for targeted reactivation campaigns alongside the **51** `61–90 day` at-risk buyers.

| inactivity_bucket | individual | corporate | subscription | total_customers | pct_of_buyers |
| --- | --- | --- | --- | --- | --- |
| 0-30 days (Active) | 18 | 23 | 26 | 67 | 12.01 |
| 31-60 days (Warm) | 21 | 11 | 20 | 52 | 9.32 |
| 61-90 days (At Risk) | 28 | 8 | 15 | 51 | 9.14 |
| 91-150 days (Churned) | 50 | 22 | 17 | 89 | 15.95 |
| 151-240 days (Churned) | 99 | 25 | 29 | 153 | 27.42 |
| 241+ days (Churned) | 94 | 24 | 28 | 146 | 26.16 |

### 1.6 Top 10 Churned Customers by Historical Net Revenue (`churn_06_churned_customers_list`)
*Business answer:* The top 10 churned accounts are all **Corporate** clients totaling over **208K** in past spend. Full 388-row prioritized win-back list: [`part2_outputs/churn_06_churned_customers_list.csv`](part2_outputs/churn_06_churned_customers_list.csv).

| priority_rank | customer_id | full_name | region_name | customer_type | first_order_date | last_order_date | days_inactive | completed_orders | lifetime_net_revenue |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 254 | Rahul Kapoor | South | Corporate | 2026-01-27 | 2026-09-10 | 101 | 15 | 31952.49 |
| 2 | 305 | Kabir Patel | South | Corporate | 2026-01-12 | 2026-06-22 | 181 | 12 | 28966.07 |
| 3 | 66 | Sneha Reddy | North | Corporate | 2026-01-23 | 2026-09-10 | 101 | 11 | 27227.65 |
| 4 | 307 | Suresh Patel | West | Corporate | 2026-03-09 | 2026-08-06 | 136 | 11 | 26719.66 |
| 5 | 225 | Aadhya Singh | South | Corporate | 2026-01-29 | 2026-06-03 | 200 | 9 | 21282.13 |
| 6 | 413 | Varun Ghosh | North | Corporate | 2026-05-20 | 2026-09-10 | 101 | 10 | 18894.5 |
| 7 | 97 | Divya Gupta | South | Corporate | 2026-01-10 | 2026-07-01 | 172 | 8 | 18529.67 |
| 8 | 29 | Diya Gupta | North | Corporate | 2026-01-07 | 2026-03-30 | 265 | 8 | 15944.83 |
| 9 | 323 | Tanvi Mishra | South | Corporate | 2026-04-12 | 2026-08-17 | 125 | 7 | 15294.49 |
| 10 | 83 | Kritika Bhatia | East | Corporate | 2026-05-23 | 2026-09-17 | 94 | 7 | 13875.89 |

---

## 2. Repeat Purchase Analysis (`sql/06_repeat_purchase_analysis.sql`)

### 2.1 Overall Repeat Purchase Summary (`repeat_01_overall_summary`)
*Business answer:* **366 of 558** buyers (**65.59%**) ordered two or more times and generated **92.25%** (`1,517,740.42`) of all completed net revenue. Returning customers re-order roughly every **21.9 days** on average.

| purchasing_customers | one_time_customers | repeat_customers | repeat_purchase_rate_pct | avg_orders_per_buyer | repeat_customer_revenue | total_completed_revenue | repeat_revenue_share_pct | avg_days_between_orders |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 558 | 192 | 366 | 65.59 | 3.41 | 1517740.42 | 1645224.73 | 92.25 | 21.9 |

### 2.2 Repeat Purchase Rate & Behaviour by Region (`repeat_02_by_region`)
*Business answer:* **South** leads in repeat rate (**71.28%**), orders per buyer (**3.93**), and repeat revenue share (**94.90%**). **West** achieves the highest average revenue per buyer (`3,296.74`) and shortest reorder cycle (**20.5 days**), while **East** trails on repeat rate (**59.57%**) and revenue per buyer (`2,209.19`).

| region_name | purchasing_customers | repeat_customers | repeat_rate_pct | avg_orders_per_buyer | avg_days_between_orders | avg_order_value | avg_revenue_per_buyer | repeat_revenue_share_pct | repeat_rate_rank |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| South | 188 | 134 | 71.28 | 3.93 | 22.9 | 808.51 | 3178.15 | 94.9 | 1 |
| West | 142 | 91 | 64.08 | 3.67 | 20.5 | 898.54 | 3296.74 | 92.7 | 2 |
| North | 134 | 85 | 63.43 | 2.93 | 21.6 | 948.8 | 2775.61 | 90.39 | 3 |
| East | 94 | 56 | 59.57 | 2.67 | 22.3 | 827.35 | 2209.19 | 86.96 | 4 |

### 2.3 Repeat Purchase Rate & Behaviour by Customer Type (`repeat_03_by_customer_type`)
*Business answer:* **Subscription** drives frequency (**82.96% repeat**, **5.78 orders/buyer**, every **13.1 days**), while **Corporate** drives monetization (**78.76% repeat**, **AOV `2,148.30`**, **`9,068.50` avg revenue/buyer**). **Individual** buyers convert to repeat just **53.23%** of the time with nearly a **30-day** gap.

| customer_type | purchasing_customers | repeat_customers | repeat_rate_pct | avg_orders_per_buyer | avg_days_between_orders | avg_order_value | avg_revenue_per_buyer | repeat_revenue_share_pct |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Subscription | 135 | 112 | 82.96 | 5.78 | 13.1 | 389.5 | 2250.43 | 96.95 |
| Corporate | 113 | 89 | 78.76 | 4.22 | 18.6 | 2148.3 | 9068.5 | 95.32 |
| Individual | 310 | 165 | 53.23 | 2.08 | 29.8 | 490.21 | 1021.54 | 77.83 |

### 2.4 Repeat Purchase Cross-Segmented: Region × Customer Type (`repeat_04_by_region_and_type`)
*Business answer:* **South Corporate** (**89.66% repeat**, **`11,996.15` avg LTV**) and **South Subscription** (**87.76%**, **6.80 orders/buyer**) are the flagship segments. Every Individual segment ranks in the bottom 4 (48.10%–59.09%), making Individual → Subscription conversion the highest-leverage retention play.

| region_name | customer_type | purchasing_customers | repeat_customers | repeat_rate_pct | avg_orders_per_buyer | avg_days_between_orders | avg_order_value | avg_ltv | repeat_rank |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| South | Corporate | 29 | 26 | 89.66 | 5.34 | 18.9 | 2244.44 | 11996.15 | 1 |
| South | Subscription | 49 | 43 | 87.76 | 6.8 | 13.9 | 397.08 | 2698.51 | 2 |
| West | Subscription | 34 | 29 | 85.29 | 6.53 | 13.2 | 382.15 | 2495.19 | 3 |
| West | Corporate | 29 | 24 | 82.76 | 4.79 | 17.0 | 2168.9 | 10395.77 | 4 |
| East | Subscription | 22 | 17 | 77.27 | 4.23 | 11.7 | 377.96 | 1597.72 | 5 |
| North | Subscription | 30 | 23 | 76.67 | 4.4 | 12.2 | 390.87 | 1719.82 | 6 |
| North | Corporate | 33 | 25 | 75.76 | 3.67 | 18.8 | 2051.55 | 7522.35 | 7 |
| East | Corporate | 22 | 14 | 63.64 | 2.82 | 20.0 | 2050.6 | 5778.97 | 8 |
| South | Individual | 110 | 65 | 59.09 | 2.28 | 30.4 | 467.64 | 1067.06 | 9 |
| North | Individual | 71 | 37 | 52.11 | 1.96 | 29.3 | 518.7 | 1015.48 | 10 |
| East | Individual | 50 | 25 | 50.0 | 1.92 | 30.9 | 472.67 | 907.53 | 11 |
| West | Individual | 79 | 38 | 48.1 | 2.03 | 28.3 | 511.4 | 1035.74 | 12 |

### 2.5 Order Frequency Distribution by Customer Type (`repeat_05_frequency_by_type`)
*Business answer:* All **38** *Power Buyers* (10+ completed orders) come exclusively from **Subscription (24)** and **Corporate (14)** — zero Individual customers reached 10+ orders.

| freq_bucket | individual | corporate | subscription | total_buyers | pct_of_buyers |
| --- | --- | --- | --- | --- | --- |
| 1 Order (One-time) | 145 | 24 | 23 | 192 | 34.41 |
| 2 Orders | 73 | 22 | 16 | 111 | 19.89 |
| 3-4 Orders | 73 | 32 | 35 | 140 | 25.09 |
| 5-9 Orders | 19 | 21 | 37 | 77 | 13.8 |
| 10+ Orders (Power Buyer) | 0 | 14 | 24 | 38 | 6.81 |

### 2.6 Top 10 Repeat Customers by Net Revenue (`repeat_06_repeat_customers_list`)
Full 366-row roster: [`part2_outputs/repeat_06_repeat_customers_list.csv`](part2_outputs/repeat_06_repeat_customers_list.csv).

| revenue_rank | customer_id | full_name | region_name | customer_type | first_order_date | last_order_date | completed_orders | avg_days_between_orders | avg_order_value | total_net_revenue |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 78 | Pranav Gupta | North | Corporate | 2026-07-15 | 2026-12-04 | 15 | 10.1 | 2238.89 | 33583.34 |
| 2 | 254 | Rahul Kapoor | South | Corporate | 2026-01-27 | 2026-09-10 | 15 | 16.1 | 2130.17 | 31952.49 |
| 3 | 305 | Kabir Patel | South | Corporate | 2026-01-12 | 2026-06-22 | 12 | 14.6 | 2413.84 | 28966.07 |
| 4 | 95 | Ananya Bansal | South | Corporate | 2026-06-18 | 2026-12-07 | 12 | 15.6 | 2269.79 | 27237.43 |
| 5 | 66 | Sneha Reddy | North | Corporate | 2026-01-23 | 2026-09-10 | 11 | 23.0 | 2475.24 | 27227.65 |
| 6 | 307 | Suresh Patel | West | Corporate | 2026-03-09 | 2026-08-06 | 11 | 15.0 | 2429.06 | 26719.66 |
| 7 | 80 | Ishita Ghosh | West | Corporate | 2026-07-30 | 2026-12-10 | 10 | 14.8 | 2626.53 | 26265.31 |
| 8 | 335 | Rohan Joshi | South | Corporate | 2026-05-03 | 2026-11-21 | 11 | 20.2 | 2277.66 | 25054.25 |
| 9 | 103 | Harsh Verma | West | Corporate | 2026-02-14 | 2026-09-22 | 12 | 20.0 | 2068.61 | 24823.27 |
| 10 | 89 | Varun Singh | South | Corporate | 2026-06-20 | 2026-12-15 | 10 | 19.8 | 2377.69 | 23776.87 |

---

## 3. Cohort Retention Analysis (`sql/07_cohort_retention_analysis.sql`)

### 3.1 Overall Monthly Cohort Retention Matrix — % Retained (`cohort_01_overall_matrix_pct`)
*Business answer:* Month-1 retention consistently sits between **28.8% and 48.1%** (~40% typical), falls to ~**25%–30%** in Month 2, **12%–25%** in Month 3, and stabilizes around **6%–11%** by Month 6 for mature cohorts (`2026-01` through `2026-06`).

| cohort_month | cohort_size | M0 | M1 | M2 | M3 | M4 | M5 | M6 | M7 | M8 | M9 | M10 | M11 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-01 | 63 | 100.0 | 46.0 | 30.2 | 25.4 | 14.3 | 20.6 | 11.1 | 11.1 | 9.5 | 3.2 | 3.2 | 3.2 |
| 2026-02 | 56 | 100.0 | 39.3 | 26.8 | 16.1 | 8.9 | 10.7 | 7.1 | 3.6 | 5.4 | 3.6 | 3.6 | — |
| 2026-03 | 50 | 100.0 | 40.0 | 32.0 | 12.0 | 14.0 | 8.0 | 6.0 | 4.0 | 2.0 | 2.0 | — | — |
| 2026-04 | 59 | 100.0 | 28.8 | 25.4 | 11.9 | 6.8 | 8.5 | 6.8 | 1.7 | 3.4 | — | — | — |
| 2026-05 | 65 | 100.0 | 44.6 | 23.1 | 16.9 | 16.9 | 10.8 | 6.2 | 6.2 | — | — | — | — |
| 2026-06 | 44 | 100.0 | 36.4 | 25.0 | 15.9 | 15.9 | 9.1 | 6.8 | — | — | — | — | — |
| 2026-07 | 56 | 100.0 | 42.9 | 23.2 | 19.6 | 16.1 | 5.4 | — | — | — | — | — | — |
| 2026-08 | 56 | 100.0 | 41.1 | 30.4 | 14.3 | 8.9 | — | — | — | — | — | — | — |
| 2026-09 | 46 | 100.0 | 39.1 | 30.4 | 17.4 | — | — | — | — | — | — | — | — |
| 2026-10 | 52 | 100.0 | 48.1 | 28.8 | — | — | — | — | — | — | — | — | — |
| 2026-11 | 9 | 100.0 | 44.4 | — | — | — | — | — | — | — | — | — | — |
| 2026-12 | 2 | 100.0 | — | — | — | — | — | — | — | — | — | — | — |

### 3.2 Overall Monthly Cohort Retention Matrix — Active Counts (`cohort_02_overall_matrix_counts`)

| cohort_month | M0 | M1 | M2 | M3 | M4 | M5 | M6 | M7 | M8 | M9 | M10 | M11 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-01 | 63 | 29 | 19 | 16 | 9 | 13 | 7 | 7 | 6 | 2 | 2 | 2 |
| 2026-02 | 56 | 22 | 15 | 9 | 5 | 6 | 4 | 2 | 3 | 2 | 2 | — |
| 2026-03 | 50 | 20 | 16 | 6 | 7 | 4 | 3 | 2 | 1 | 1 | — | — |
| 2026-04 | 59 | 17 | 15 | 7 | 4 | 5 | 4 | 1 | 2 | — | — | — |
| 2026-05 | 65 | 29 | 15 | 11 | 11 | 7 | 4 | 4 | — | — | — | — |
| 2026-06 | 44 | 16 | 11 | 7 | 7 | 4 | 3 | — | — | — | — | — |
| 2026-07 | 56 | 24 | 13 | 11 | 9 | 3 | — | — | — | — | — | — |
| 2026-08 | 56 | 23 | 17 | 8 | 5 | — | — | — | — | — | — | — |
| 2026-09 | 46 | 18 | 14 | 8 | — | — | — | — | — | — | — | — |
| 2026-10 | 52 | 25 | 15 | — | — | — | — | — | — | — | — | — |
| 2026-11 | 9 | 4 | — | — | — | — | — | — | — | — | — | — |
| 2026-12 | 2 | — | — | — | — | — | — | — | — | — | — | — |

### 3.3 Weighted Cohort Retention by Region (`cohort_03_retention_by_region`)
*Business answer:* **South** achieves the strongest long-term retention (**23.2% M3, 11.0% M6**), followed by **West** (**18.1% M3, 8.1% M6**). **East** loses momentum sharply after M1 (dropping from **44.1%** to **1.8%** at M6), while **North** shows the weakest M1 (**32.8%**) and M3 (**8.8%**).

| region_name | total_buyers | M0_pct | M1_pct | M2_pct | M3_pct | M4_pct | M5_pct | M6_pct | M3_rank |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| South | 188 | 100.0 | 44.4 | 29.9 | 23.2 | 17.6 | 17.6 | 11.0 | 1 |
| West | 142 | 100.0 | 41.5 | 32.1 | 18.1 | 14.2 | 11.2 | 8.1 | 2 |
| East | 94 | 100.0 | 44.1 | 16.5 | 13.9 | 8.8 | 3.2 | 1.8 | 3 |
| North | 134 | 100.0 | 32.8 | 26.5 | 8.8 | 7.1 | 5.4 | 5.1 | 4 |

### 3.4 Weighted Cohort Retention by Customer Type (`cohort_04_retention_by_customer_type`)
*Business answer:* By Month 6, **Subscription (17.3%)** and **Corporate (16.7%)** retain customers at roughly **17×** the rate of **Individual (1.0%)** buyers. The sharpest drop-off for Individual accounts occurs immediately between M0 and M1 (only **29.0%** return in Month 1).

| customer_type | total_buyers | M0_pct | M1_pct | M2_pct | M3_pct | M4_pct | M5_pct | M6_pct |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Subscription | 135 | 100.0 | 56.7 | 45.5 | 28.7 | 26.3 | 19.5 | 17.3 |
| Corporate | 113 | 100.0 | 54.5 | 27.8 | 23.2 | 22.1 | 19.2 | 16.7 |
| Individual | 310 | 100.0 | 29.0 | 19.5 | 9.6 | 4.5 | 4.7 | 1.0 |

### 3.5 Cross-Segmented Retention: Region × Customer Type (`cohort_05_retention_by_region_and_type`)
*Business answer:* **South Subscription (39.0% M3)**, **South Corporate (38.5% M3, 27.3% M6)**, and **West Corporate (30.8% M3)** are the top three retained cohorts. Conversely, **East Corporate (5.9% M3, 0.0% M6)** and **North Individual (4.5% M3, 0.0% M6)** suffer near-total attrition past M3.

| region_name | customer_type | total_buyers | eligible_M1 | M1_pct | M2_pct | eligible_M3 | M3_pct | eligible_M6 | M6_pct | M3_rank |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| South | Subscription | 49 | 48 | 64.6 | 53.2 | 41 | 39.0 | 28 | 21.4 | 1 |
| South | Corporate | 29 | 29 | 58.6 | 25.0 | 26 | 38.5 | 22 | 27.3 | 2 |
| West | Corporate | 29 | 29 | 69.0 | 46.4 | 26 | 30.8 | 13 | 15.4 | 3 |
| East | Subscription | 22 | 22 | 40.9 | 22.7 | 17 | 29.4 | 11 | 9.1 | 4 |
| West | Subscription | 34 | 34 | 64.7 | 54.5 | 28 | 28.6 | 19 | 21.1 | 5 |
| North | Subscription | 30 | 30 | 46.7 | 40.0 | 29 | 13.8 | 17 | 11.8 | 6 |
| North | Corporate | 33 | 33 | 42.4 | 21.9 | 30 | 13.3 | 16 | 12.5 | 7 |
| South | Individual | 110 | 110 | 31.8 | 21.1 | 97 | 12.4 | 68 | 1.5 | 8 |
| East | Individual | 50 | 50 | 44.0 | 14.3 | 45 | 11.1 | 35 | 0.0 | 9 |
| West | Individual | 79 | 79 | 21.5 | 17.7 | 73 | 9.6 | 54 | 1.9 | 10 |
| East | Corporate | 22 | 21 | 47.6 | 15.0 | 17 | 5.9 | 9 | 0.0 | 11 |
| North | Individual | 71 | 71 | 22.5 | 22.9 | 66 | 4.5 | 45 | 0.0 | 12 |

### 3.6 Additional Detailed Cohort Exports
Tidy long-format outputs ready for BI/dashboard charting (Power BI, Tableau, Excel pivot tables):
- [`part2_outputs/cohort_06_quarterly_by_region_long.csv`](part2_outputs/cohort_06_quarterly_by_region_long.csv) (**92 rows** — quarterly cohort × region × month index)
- [`part2_outputs/cohort_07_monthly_by_customer_type_long.csv`](part2_outputs/cohort_07_monthly_by_customer_type_long.csv) (**188 rows** — monthly cohort × customer type × month index)

---

## Business Recommendations

1. **Prioritize Corporate win-back immediately:** 71 churned Corporate accounts represent `533,963.42` (**61.0%**) of churned historical revenue. Start account-manager outreach with the top 10–25 accounts in `churn_06_churned_customers_list.csv` (especially South and North).
2. **Fix North & East retention gaps:** North posts the highest churn (`77.61%`) and lowest M3 retention (`8.8%`); East collapses from M1 (`44.1%`) to M6 (`1.8%`). Audit delivery SLA, cancellation/refund rates, and cuisine mix at `CK-N01..03` and `CK-E01..03`.
3. **Convert 1-time Individual buyers within 30 days:** Individual M1 retention is only `29.0%` with a `29.8`-day reorder gap. Launch a second-order incentive (days 10–20) and promote low-friction **Subscription** meal plans to lift repeat rates toward the `82.96%` Subscription benchmark.
4. **Automate the 61–90 day At-Risk trigger:** **51** active-base buyers are currently approaching the 90-day churn threshold; triggering personalized win-back offers at day 60 protects repeat revenue before churn becomes permanent.

---

## Reproducing These Results

```bash
python run_part2_analysis.py
```

SQL scripts:
- [`sql/05_churn_analysis.sql`](sql/05_churn_analysis.sql) — 6 churn queries
- [`sql/06_repeat_purchase_analysis.sql`](sql/06_repeat_purchase_analysis.sql) — 6 repeat-purchase queries
- [`sql/07_cohort_retention_analysis.sql`](sql/07_cohort_retention_analysis.sql) — 7 cohort-retention queries
