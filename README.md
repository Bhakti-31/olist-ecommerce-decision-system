# Olist E-Commerce Decision System

## Business Problem
Olist is a Brazilian e-commerce marketplace with ~96K orders across multiple states and product categories. While overall ratings average 4.08/5, 13.39% of orders receive 1- or 2-star reviews. Operations teams needed to answer three practical questions:
1. Where are delivery delays concentrated geographically?
2. What are customers actually complaining about in Portuguese reviews?
3. If logistics cut delivery delays by X days, how many late orders get rescued and how much does the review score improve?

## Architecture & Tech Stack
* **Database & Modeling (MySQL):** Built a Star Schema (`fact_orders` connected to `dim_customers`, `dim_products`, `dim_sellers`, and `dim_review_causes`).
* **Data Processing & Text Classification (Python):** Cleaned order/delivery timestamps, calculated delivery delay metrics, and classified 1,000 negative Portuguese reviews into 5 root-cause categories with English summaries.
* **BI & Simulation (Power BI, DAX):** Built a 3-page interactive report with a dedicated `_Measures` table and a dynamic What-If parameter (`Delay Reduction (Days)`).

## Key Findings
* **Scale & Baseline:** R$ 15.42M in total revenue across 96K orders (110K items, R$ 159.83 AOV).
* **Logistics Bottlenecks:** 6.77% of all orders arrive late, with northeast states like Alagoas (AL), Maranhão (MA), and Sergipe (SE) showing the highest late-delivery rates.
* **Root Causes of Bad Reviews (1,000-review sample):**
  * Late Delivery: 415 (41.5%)
  * Wrong/Missing Item: 286 (28.6%)
  * Poor Quality: 114 (11.4%)
  * Other: 113 (11.3%)
  * Damaged Product: 72 (7.2%)
* **What-If Simulation Impact:** Reducing delivery delays by **5 days** rescues **2,770 late orders** and lifts the overall average review score from **4.08 to 4.13**.

## Dashboard Preview

### 1. Executive Overview
![Executive Overview](screenshots/page1_overview.png)

### 2. AI Root-Cause Diagnostics
![AI Root-Cause Diagnostics](screenshots/page2_diagnostics.png)

### 3. What-If Delay Simulator
![What-If Delay Simulator](screenshots/page3_simulator.png)

## Files in This Repository
* `Olist_Decision_System.pbix` — Interactive Power BI Desktop file
* `Olist_Decision_System.pdf` — Static 3-page export for quick viewing
* `sql/` — Star schema creation and analytical queries
* `notebooks/` — Python data prep and review classification scripts

## Data Source
[Brazilian E-Commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)