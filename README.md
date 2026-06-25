# 💊 Medicine Management System (MMS)

> A **MySQL-based pharmacy inventory & sales management system** featuring normalized schema, ACID transactions, automated triggers, and window-function analytics.


---

## 📑 Table of Contents

- [Overview](#-overview)
- [Key Features](#-key-features)
- [Tech Stack](#-tech-stack)
- [Database Schema](#-database-schema)
- [Project Structure](#-project-structure)
- [Getting Started](#-getting-started)
- [Usage Examples](#-usage-examples)
- [SQL Concepts Demonstrated](#-sql-concepts-demonstrated)
- [Analytical Queries](#-analytical-queries)
- [Interview Talking Points](#-interview-talking-points)
- [License](#-license)

---

## 📖 Overview

The **Medicine Management System (MMS)** is a relational database project designed to manage the day-to-day operations of a pharmacy. It handles medicine inventory, customer sales, supplier orders, and provides business analytics through advanced SQL features.

### 🎯 Problem Solved

A pharmacy needs to:
- Track medicine stock levels in real-time
- Automatically reorder medicines when stock runs low
- Process sales with proper price validation and discount logic
- Maintain audit trails of all transactions
- Generate business reports (top-selling medicines, revenue trends, customer insights)

This project implements all of the above using pure **MySQL 8.0** — no application code, just the database layer.

### 📊 Scale

| Entity | Count |
|--------|-------|
| Medicines | 85+ |
| Customers | 50 |
| Suppliers | 10 |
| Tables | 6 |
| Views | 5 |
| Functions | 3 |
| Stored Procedures | 4 |
| Triggers | 3 |
| Indexes | 10 |

---

## ✨ Key Features

### 1. 🏗️ Normalized Schema (3NF)
- 6 properly normalized tables with primary keys, foreign keys, and constraints
- Audit columns (`created_at`, `updated_at`, `is_active`) on all tables
- Email validation via regex CHECK constraints
- ENUM types for status fields (prevents invalid values)

### 2. ⚡ ACID Transactions
- `sp_process_sale` procedure wraps sale-insert + stock-decrement in a single atomic transaction
- Proper error handling with `DECLARE EXIT HANDLER`
- Automatic rollback on any failure

### 3. 🤖 Automated Triggers
- **Pre-sale validation**: enforces stock availability + MRP pricing rules
- **Post-sale stock update**: automatically decrements inventory
- **Auto-reorder**: creates purchase orders when stock crosses reorder level (per-medicine supplier lookup, no hardcoding)

### 4. 📊 Analytical Views
- `v_low_stock` — medicines needing reorder
- `v_sales_summary` — per-medicine sales aggregates
- `v_top_medicines` — top performers ranked by revenue using `RANK()`
- `v_supplier_summary` — supplier scorecard
- `v_customer_summary` — customer lifetime value

### 5. 🔢 User-Defined Functions
- `fn_calculate_discount` — tiered discount logic based on order value
- `fn_get_monthly_revenue` — revenue for any given month/year
- `fn_get_stock_status` — returns 'OK' / 'WATCH' / 'REORDER NOW' / 'OUT OF STOCK'

### 6. 📈 Advanced Analytics
- Month-over-month revenue growth using `LAG()` window function
- Category-wise revenue share with subqueries
- Customer lifetime value leaderboard with `RANK()`
- Top 10 medicines by all-time revenue

### 7. 🚀 Performance Optimization
- 10 strategic indexes on hot query paths (`sale_date`, `med_name`, `order_status`, etc.)
- Generated (computed) columns for `total_sale_price` and `total_order_price`
- Efficient view design with layered architecture

---

## 🛠️ Tech Stack

| Component | Technology |
|-----------|------------|
| Database Engine | MySQL 8.0+ |
| Query Language | SQL (MySQL dialect) |
| Schema Design | 3rd Normal Form (3NF) |
| Transaction Model | ACID-compliant |
| Analytics | Window Functions (`RANK`, `LAG`) |
| Data Integrity | CHECK constraints, FOREIGN KEYS, UNIQUE, regex validation |

---

## 🗄️ Database Schema

### Entity-Relationship Overview

```
┌──────────────┐       ┌──────────────┐       ┌──────────────────┐
│  suppliers   │       │  customers   │       │    medicines     │
│──────────────│       │──────────────│       │──────────────────│
│ supplier_id  │◄──┐   │ customer_id  │◄──┐   │ med_id (PK)      │
│ supplier_name│   │   │ customer_name│   │   │ med_name         │
│ email        │   │   │ email        │   │   │ med_qty          │
│ phone        │   │   │ phone        │   │   │ reorder_level    │
│ is_active    │   │   │ is_active    │   │   │ reorder_qty      │
│ created_at   │   │   │ created_at   │   │   │ supplier_id (FK) ┘
└──────────────┘   │   └──────────────┘   │   │ category         │
                   │                      │   │ is_active        │
                   │                      │   │ created_at       │
                   │                      │   └──────────────────┘
                   │                      │            │
                   │                      │            ▼
                   │                      │   ┌──────────────────┐
                   │                      │   │ medicine_prices  │
                   │                      │   │──────────────────│
                   │                      │   │ med_id (FK, PK)  │
                   │                      │   │ unit_price       │
                   │                      │   │ last_updated     │
                   │                      │   └──────────────────┘
                   │                      │
                   │                      │   ┌──────────────────┐
                   └──────────────────────┤   │   sell_orders    │
                                          │   │──────────────────│
                                          │   │ sale_id (PK)     │
                                          │   │ med_id (FK)      │
                                          │   │ customer_id (FK) ┘
                                          │   │ quantity_sold    │
                                          │   │ unit_price       │
                                          │   │ discount_pct     │
                                          │   │ total_sale_price │ (generated)
                                          │   │ sale_date        │
                                          │   └──────────────────┘
                                          │
                                          │   ┌──────────────────┐
                                          └──►│    buy_orders    │
                                              │──────────────────│
                                              │ order_id (PK)    │
                                              │ med_id (FK)      │
                                              │ supplier_id (FK) ┘
                                              │ order_quantity   │
                                              │ unit_price       │
                                              │ total_order_price│ (generated)
                                              │ order_status     │
                                              │ order_date       │
                                              │ received_date    │
                                              └──────────────────┘
```

### Table Descriptions

| Table | Purpose |
|-------|---------|
| `suppliers` | Companies that supply medicines to the pharmacy |
| `customers` | People who buy medicines from the pharmacy |
| `medicines` | The pharmacy's inventory with stock levels & reorder rules |
| `medicine_prices` | Current MRP for each medicine (separate for normalization) |
| `sell_orders` | Sales transactions (customer buys medicine) |
| `buy_orders` | Purchase orders (pharmacy buys from supplier) |

---

## 📂 Project Structure

```
medicine-management-system/
│
├── medicine_management_system.sql   # Main SQL script (900 lines)
├── README.md                        # This file
└── LICENSE                          # MIT License
```

### SQL File Sections

The `medicine_management_system.sql` file is organized into 10 logical sections:

```
SECTION 1  → Database Setup
SECTION 2  → Tables (6 tables with constraints)
SECTION 3  → Sample Data (85 medicines, 50 customers, 10 suppliers)
SECTION 4  → Indexes (10 indexes on hot paths)
SECTION 5  → Views (5 analytical views)
SECTION 6  → Functions (3 user-defined functions)
SECTION 7  → Stored Procedures (4 procedures)
SECTION 8  → Triggers (3 automated triggers)
SECTION 9  → Demo / Transaction Examples
SECTION 10 → Analytical Queries (7 advanced queries)
```

---

## 🚀 Getting Started

### Prerequisites

- **MySQL 8.0+** (required for `GENERATED ALWAYS AS`, `ENUM`, window functions)
- MySQL Workbench (recommended GUI) or MySQL CLI

### Installation

#### Option A: Using MySQL CLI

```bash
# 1. Clone the repo
git clone https://github.com/prashanthakur004/medicine-management-system.git
cd medicine-management-system

# 2. Run the SQL script
mysql -u root -p < medicine_management_system.sql
```

#### Option B: Using MySQL Workbench

1. Open MySQL Workbench
2. Connect to your local MySQL server
3. `File → Open SQL Script` → select `medicine_management_system.sql`
4. Click the ⚡ lightning icon to execute

#### Option C: Using phpMyAdmin

1. Open phpMyAdmin
2. Click **Import** tab
3. Choose `medicine_management_system.sql`
4. Click **Go**

### Verification

After running the script, verify everything is set up:

```sql
USE medicine_management;

-- Count all objects
SELECT 'Tables' AS object_type, COUNT(*) AS count FROM information_schema.tables WHERE table_schema = 'medicine_management'
UNION ALL
SELECT 'Views', COUNT(*) FROM information_schema.views WHERE table_schema = 'medicine_management'
UNION ALL
SELECT 'Functions', COUNT(*) FROM information_schema.routines WHERE routine_schema = 'medicine_management' AND routine_type = 'FUNCTION'
UNION ALL
SELECT 'Procedures', COUNT(*) FROM information_schema.routines WHERE routine_schema = 'medicine_management' AND routine_type = 'PROCEDURE'
UNION ALL
SELECT 'Triggers', COUNT(*) FROM information_schema.triggers WHERE trigger_schema = 'medicine_management';
```

**Expected output:**

```
object_type | count
------------|------
Tables      | 6
Views       | 5
Functions   | 3
Procedures  | 4
Triggers    | 3
```

---

## 💻 Usage Examples

### Example 1: Process a Sale (ACID Transaction)

```sql
-- Sell 50 units of Paracetamol (med_id 1000) to customer #3
-- Auto-applies discount based on order value
CALL sp_process_sale(
    1000,       -- med_id (Paracetamol)
    3,          -- customer_id
    50,         -- quantity
    3.00,       -- unit_price (must be >= MRP of 2.50)
    NULL,       -- discount_pct (NULL = auto-calculate)
    @sale_id,   -- OUT: generated sale ID
    @msg        -- OUT: status message
);

-- View the result
SELECT @sale_id AS sale_id, @msg AS message;
```

**Output:**
```
sale_id | message
--------|-----------------------------------------------------------
1       | Sale recorded. Sale ID: 1. Discount applied: 5.00%
```

### Example 2: Bulk Replenish Low-Stock Medicines

```sql
-- Auto-create buy orders for all medicines below reorder level
CALL sp_replenish_low_stock(@created);
SELECT @created AS orders_created;
```

### Example 3: Receive a Supplier Order (Restock)

```sql
-- Mark buy order #1 as received → stock increases, price updates
CALL sp_receive_buy_order(1, @msg);
SELECT @msg;
```

### Example 4: Generate Monthly Business Report

```sql
-- Get comprehensive monthly analytics
CALL sp_generate_monthly_report(6, 2024);
-- Returns: KPIs, top 5 medicines, top 5 customers, low-stock alerts
```

### Example 5: Use Functions in Queries

```sql
-- Check stock status of a specific medicine
SELECT fn_get_stock_status(1000) AS status;
-- Output: 'OK'

-- Get total revenue for June 2024
SELECT fn_get_monthly_revenue(6, 2024) AS revenue;
-- Output: 45230.50

-- Calculate discount for a 3000-rupee order
SELECT fn_calculate_discount(100, 30.00) AS discount_pct;
-- Output: 10.00 (10% discount for orders >= 2000)
```

### Example 6: View Analytical Reports

```sql
-- See all medicines that need reordering
SELECT * FROM v_low_stock;

-- Top 10 medicines by revenue
SELECT * FROM v_top_medicines LIMIT 10;

-- Supplier performance scorecard
SELECT * FROM v_supplier_summary ORDER BY total_order_value DESC;

-- Customer lifetime value leaderboard
SELECT * FROM v_customer_summary ORDER BY lifetime_value DESC LIMIT 10;
```

---

## 🧠 SQL Concepts Demonstrated

This project showcases a wide range of SQL features that recruiters look for:

| Concept | Where Used |
|---------|------------|
| **Normalization (3NF)** | Separate `medicine_prices` table |
| **Primary & Foreign Keys** | All 6 tables |
| **CHECK Constraints** | Email regex, quantity > 0, price > 0 |
| **UNIQUE Constraints** | Email columns |
| **ENUM Types** | `order_status` field |
| **Generated Columns** | `total_sale_price`, `total_order_price` |
| **Audit Columns** | `created_at`, `updated_at`, `is_active` |
| **Soft Deletes** | `is_active` boolean flag |
| **Indexes** | 10 indexes on hot paths |
| **Views (Layered)** | `v_top_medicines` built on `v_sales_summary` |
| **User-Defined Functions** | 3 UDFs |
| **Stored Procedures** | 4 procedures with OUT parameters |
| **Triggers (BEFORE/AFTER)** | 3 triggers for automation |
| **ACID Transactions** | `START TRANSACTION`, `COMMIT`, `ROLLBACK` |
| **Error Handling** | `DECLARE EXIT HANDLER FOR SQLEXCEPTION` |
| **Window Functions** | `RANK()`, `LAG()` |
| **CTEs / Subqueries** | Category revenue share query |
| **CASE Expressions** | Stock status logic |
| **COALESCE** | NULL handling in aggregates |
| **Regex Validation** | Email format enforcement |

---

## 📈 Analytical Queries

### Query 1: Top 10 Medicines by Revenue
```sql
SELECT * FROM v_top_medicines LIMIT 10;
```

### Query 2: Month-over-Month Revenue Growth
```sql
SELECT
    YEAR(sale_date)  AS y,
    MONTH(sale_date) AS m,
    SUM(total_sale_price) AS monthly_revenue,
    LAG(SUM(total_sale_price)) OVER (ORDER BY YEAR(sale_date), MONTH(sale_date)) AS prev_month,
    ROUND(
        (SUM(total_sale_price) - LAG(SUM(total_sale_price))
            OVER (ORDER BY YEAR(sale_date), MONTH(sale_date)))
        / LAG(SUM(total_sale_price))
            OVER (ORDER BY YEAR(sale_date), MONTH(sale_date))
        * 100, 2
    ) AS mom_growth_pct
FROM sell_orders
GROUP BY YEAR(sale_date), MONTH(sale_date)
ORDER BY y DESC, m DESC;
```

### Query 3: Category-wise Revenue Share
```sql
SELECT
    m.category,
    COUNT(s.sale_id)                  AS transactions,
    SUM(s.total_sale_price)           AS revenue,
    ROUND(SUM(s.total_sale_price)
          / (SELECT SUM(total_sale_price) FROM sell_orders) * 100, 2) AS pct_share
FROM sell_orders s
JOIN medicines m ON m.med_id = s.med_id
GROUP BY m.category
ORDER BY revenue DESC;
```

### Query 4: Customer Lifetime Value Leaderboard
```sql
SELECT
    customer_name, lifetime_value, total_orders,
    RANK() OVER (ORDER BY lifetime_value DESC) AS clv_rank
FROM v_customer_summary
WHERE total_orders > 0
ORDER BY clv_rank
LIMIT 10;
```

---

## 🎤 Interview Talking Points

### Q: Explain the ACID properties in your project.
> *"I implemented ACID transactions in my `sp_process_sale` procedure. When a sale is made, two operations happen atomically — the sale is recorded in `sell_orders` and the stock is decremented in `medicines`. I wrapped these in `START TRANSACTION` and `COMMIT`. If any error occurs (e.g., insufficient stock), the `DECLARE EXIT HANDLER` catches it and performs `ROLLBACK`, ensuring atomicity — either both succeed or neither does."*

### Q: Why did you use triggers instead of application code?
> *"Triggers keep business logic close to the data, ensuring consistency even if multiple applications connect to the same database. For example, my `trg_medicines_after_update` trigger automatically creates a purchase order when stock drops below reorder level — no matter who updates the medicines table, the reorder logic always fires."*

### Q: What's the difference between a function and a stored procedure?
> *"A function returns a single value and can be used inside `SELECT` statements — like my `fn_calculate_discount` which returns a percentage. A procedure performs actions and is called with `CALL` — like my `sp_process_sale` which inserts rows and updates stock. Functions can't modify data; procedures can."*

### Q: What are window functions and where did you use them?
> *"Window functions perform calculations across rows without collapsing them. I used `RANK()` in my `v_top_medicines` view to rank medicines by revenue, and `LAG()` in my month-over-month growth query to compare current month revenue with the previous month."*

### Q: How did you handle data integrity?
> *"Multiple layers: PRIMARY KEYS prevent duplicate rows, FOREIGN KEYS ensure referential integrity, CHECK constraints enforce business rules (positive quantities, valid email format via regex), UNIQUE constraints prevent duplicate emails, and ENUM types restrict status fields to valid values only."*

### Q: How did you optimize performance?
> *"I added 10 indexes on columns frequently used in WHERE clauses and JOINs — like `sale_date`, `med_name`, and `order_status`. I also used generated columns for computed values like `total_sale_price` to avoid recalculating on every query."*

---

## 📜 License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.

```
MIT License

Copyright (c) 2024 Prashant Thakur

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files...
```

---

## 👤 Author

**Prashant Thakur**
- 📧 Email: prashantgm2003@gmail.com
- 💼 LinkedIn: [linkedin.com/in/prashant-thakur004](https://www.linkedin.com/in/prashant-thakur004/)
- 🐙 GitHub: [github.com/prashanthakur004](https://github.com/prashanthakur004)

---

## ⭐ Show Your Support

If you found this project helpful, please consider:
- ⭐ Starring the repository
- 🍴 Forking it for your own use
- 📢 Sharing it with others

---

*Built with ❤️ and SQL*
