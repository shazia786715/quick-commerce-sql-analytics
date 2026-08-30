# 🗂️ Database Schema — Quick-Commerce Warehouse

This diagram shows every table used across the five analysis modules and how they relate.
GitHub renders Mermaid diagrams natively, so this file displays as a visual ER diagram
directly in the repo.

```mermaid
erDiagram
    dim_customer ||--o{ fact_orders : places
    dim_customer ||--o{ dim_customer : "referred by"
    dim_dark_store ||--o{ fact_orders : fulfills
    dim_dark_store ||--o{ dim_rider : "based at"
    dim_rider ||--o{ fact_orders : delivers
    fact_orders ||--o{ fact_order_event : "has events"
    fact_orders ||--o{ fact_order_item : "contains"
    dim_sku ||--o{ fact_order_item : "sold as"

    dim_customer {
        int customer_id PK
        varchar customer_name
        varchar city
        varchar acquisition_channel
        int referrer_id FK
        date signup_date
    }

    dim_dark_store {
        int store_id PK
        varchar store_name
        varchar city
    }

    dim_rider {
        int rider_id PK
        varchar rider_name
        int store_id FK
    }

    dim_sku {
        int sku_id PK
        varchar product_name
        varchar category
        varchar brand
        decimal marketplace_fee_pct
        tinyint is_loss_leader
    }

    fact_orders {
        int order_id PK
        int customer_id FK
        int store_id FK
        int rider_id FK
        datetime order_ts
        enum order_status
        decimal final_amount
        varchar return_reason
    }

    fact_order_event {
        bigint event_id PK
        int order_id FK
        enum event_type
        datetime event_ts
    }

    fact_order_item {
        bigint order_item_id PK
        int order_id FK
        int sku_id FK
        int quantity
        decimal unit_price
        decimal unit_cost
    }

    fact_marketing_spend {
        int spend_id PK
        varchar channel
        date spend_month
        decimal spend_amount
        int new_customers_attributed
    }
```

## Table reference by module

| Module | Tables used |
|---|---|
| 01 — Order Funnel & SLA | `fact_order_event`, `fact_orders`, `dim_dark_store` |
| 02 — Cohort Retention | `fact_orders`, `dim_customer` |
| 03 — SKU Profitability & Pareto | `fact_order_item`, `dim_sku`, `fact_orders` |
| 04 — Rider Utilisation | `fact_order_event`, `fact_orders`, `dim_rider` |
| 05 — CAC, LTV & Referrals | `fact_marketing_spend`, `dim_customer`, `fact_orders` |

`fact_marketing_spend` is not tied to `fact_orders` at row-level — it stores channel-level
monthly spend and attributed sign-ups (matches how marketing platforms report acquisition
data), which is why module 5 joins it to `dim_customer.acquisition_channel` rather than
to individual orders.
