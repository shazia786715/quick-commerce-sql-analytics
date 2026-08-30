# 🛵 Quick-Commerce SQL Analytics

**An end-to-end SQL analytics project on a quick-commerce dataset** — modeled on the kind of data a Data Analyst at Blinkit, Zepto, Flipkart, or Uber works with daily. One warehouse, five business-critical analyses, built entirely in MySQL.

![SQL](https://img.shields.io/badge/SQL-MySQL_8.0-blue?style=flat-square) ![Status](https://img.shields.io/badge/Status-Complete-brightgreen?style=flat-square) ![Modules](https://img.shields.io/badge/Modules-5%2F5-success?style=flat-square)

---

## 📌 What this project is

Dark stores, delivery riders, an order-event stream, SKU economics, marketing spend, and a self-referencing referral tree — all interlocking so that the **same tables answer very different business questions**. This repo contains five independent SQL modules, each solving a real operational or growth question end-to-end (business question → query → plain-English answer).

**Environment:** 6,000 customers · 26,504 orders · 128,815 order events · 180 SKUs · 220 riders · 38 dark stores · 11 cities · Jan 2024 – Jun 2025

---

## 📂 Repository structure

| File | Module | Core SQL Skills |
|---|---|---|
| [`mysql_quickcommerce.sql`](./mysql_quickcommerce.sql) | **Schema + sample data generator** | `CREATE TABLE`, FKs, stored procedures for synthetic data |
| [`schema_diagram.md`](./schema_diagram.md) | **Entity-relationship diagram** | Mermaid ER diagram of all 8 tables |
| [`01_order_funnel_sla.sql`](./01_order_funnel_sla.sql) | Order Funnel & Delivery SLA | Self-joins, `TIMESTAMPDIFF`, `CASE WHEN`, window functions |
| [`02_cohort_retention.sql`](./02_cohort_retention.sql) | Cohort Retention & Repeat Purchase | Window functions, cohort-month pivoting, `TIMESTAMPDIFF` |
| [`03_sku_profitability_pareto.sql`](./03_sku_profitability_pareto.sql) | SKU Profitability & Pareto (80/20) | `NTILE`, `HAVING`, running/cumulative aggregates |
| [`04_rider_utilisation.sql`](./04_rider_utilisation.sql) | Rider Utilisation | Gaps-and-islands, `LAG`, `PARTITION BY`, hour bucketing |
| [`05_growth_cac_ltv_referrals.sql`](./05_growth_cac_ltv_referrals.sql) | CAC, LTV & Referral Chains | Recursive CTE, multi-table joins, `NULLIF` safe division |

Every query in every file follows the same format:

```sql
-- Q: <business question>
SELECT ...
-- ANSWER: <finding, in plain English>
```

---

## 🗂️ Schema

Eight tables — three dimension tables (`dim_customer`, `dim_dark_store`, `dim_rider`, `dim_sku`),
and four fact tables (`fact_orders`, `fact_order_event`, `fact_order_item`, `fact_marketing_spend`).
See [`schema_diagram.md`](./schema_diagram.md) for the full entity-relationship diagram and a
table-to-module reference.

---

## 🔎 Key findings by module

*(Findings below are from the author's original analysis run. Because `mysql_quickcommerce.sql`
generates randomized sample data, re-running it will reproduce the same kind of tables and
relationships but not the exact same numbers — see "How to run" below.)*

### 1️⃣ Order Funnel & Delivery SLA

- 92.1% of orders are delivered; the **biggest funnel leak is Placed→Accepted (3.3%)**
- Average delivery time: **11.1 min** (range: 4–41 min)
- **8.5% of orders breach the 15-minute SLA**
- Worst dark store: **Nagpur DS-1 at 23.3% breach rate** — nearly 3x the average
- Dinner rush is the slowest window (11.7 min vs 10.4 min off-peak)
- Overall cancellation rate: **7.89%**

### 2️⃣ Cohort Retention & Repeat Purchase

- **85.2% of customers place more than one order**
- 18 monthly cohorts tracked (Jan 2024 – Jun 2025), growing from 29 → 478 new customers/month
- Month-1 retention holds steady at **~40–52%** across cohorts — no decay as the business scales

### 3️⃣ SKU Profitability & Pareto (ABC)

- Top SKU: **Pampers Baby Cereal (₹4.42L profit)**
- **Exactly 15 SKUs are loss-making** — confirmed delisting candidates (worst: Farm Apple 1kg, -₹2.17L)
- Classic 80/20 curve: **top 20% of SKUs generate 68% of total profit**
- Most profitable category: Packaged Food (₹14.4L); weakest: Cold Drinks & Juices (₹4.0L)

### 4️⃣ Rider Utilisation

- Busiest rider: **Sunil Nair — 772 orders**
- Active-streak gap between orders: **~28.7 minutes** when riders are working continuously
- **Morning shift is the busiest** at 62.5 orders/rider — over 5x the Evening/Night shift
- Most understaffed hours: **9 AM, 12 PM, and 8 AM** (highest orders-per-rider ratio)

### 5️⃣ CAC, LTV & Referral Chains

- Cheapest acquisition channel: **Social Ads (₹416 CAC)**; priciest: **Affiliate (₹727 CAC)**
- Most efficient channel: **Paid Search — 18.31x LTV:CAC ratio**
- Referral chains run **5 levels deep**, with 970 of 6,000 customers (16.2%) acquired via referral

---

## 🛠️ Tech stack

- **Database:** MySQL 8.0 (tested on MariaDB 10.11 as well)
- **Techniques used:** self-joins, recursive CTEs, window functions (`NTILE`, `LAG`, `PARTITION BY`), `CASE WHEN` bucketing, gaps-and-islands sessionization, multi-table joins, safe division with `NULLIF`

## 🚀 How to run

```sql
-- 1. Load the schema and generate sample data
SOURCE mysql_quickcommerce.sql;

-- 2. Point every session at the database
USE quickcommerce;

-- 3. Run any module file top to bottom
SOURCE 01_order_funnel_sla.sql;
```

By default the generator creates a smaller dataset (1,200 customers / 6,000 orders) so it
runs quickly on any machine. To reproduce data closer to the original scale quoted above,
edit the `@n_customers`, `@n_dark_stores`, `@n_riders`, `@n_skus`, and `@n_orders` variables
near the top of `mysql_quickcommerce.sql` before running it.

Every query in every module has been verified to run end-to-end against this schema.

---

## 👤 Author

**Shazia Noori** — Data Analyst
[LinkedIn](https://www.linkedin.com/in/shazia-noori-7a6abb3a4)
