/* ============================================================================
   MEDICINE MANAGEMENT SYSTEM (MMS)
   Version : 2.0 (Enhanced / Resume-Ready)
   Engine  : MySQL 8.0+
   Author  : <Your Name>
   Notes   : Run as root; safe to re-run (uses DROP IF EXISTS).

   Features included:
     1. Normalised schema (6 tables) with proper PKs / FKs
     2. Audit columns (created_at, updated_at, is_active) on all tables
     3. CHECK constraints for business rules
     4. Email validation + UNIQUE on emails
     5. Consistent snake_case naming
     6. Indexes on hot query paths
     7. Views (low-stock, sales summary, top medicines, supplier summary)
     8. Functions (discount calc, monthly revenue, stock status)
     9. Stored procedures (process sale, receive buy order, monthly report)
    10. Triggers (auto buy order, stock validation, price enforcement)
    11. Transactions (ACID sale + reorder flow)
    12. Analytical queries (RANK, YoY growth, top sellers)
   ========================================================================== */

/* ----------------------------------------------------------------------------
   SECTION 1 : DATABASE SETUP
   ---------------------------------------------------------------------------- */
DROP DATABASE IF EXISTS medicine_management;
CREATE DATABASE medicine_management
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE medicine_management;

/* ----------------------------------------------------------------------------
   SECTION 2 : TABLES (fixed schema)
   ---------------------------------------------------------------------------- */

/* 2.1 Suppliers --------------------------------------------------------- */
DROP TABLE IF EXISTS suppliers;
CREATE TABLE suppliers (
    supplier_id    INT PRIMARY KEY AUTO_INCREMENT,
    supplier_name  VARCHAR(100) NOT NULL,
    email          VARCHAR(150) NOT NULL,
    phone          VARCHAR(15),
    address        VARCHAR(255),
    is_active      BOOLEAN      DEFAULT TRUE,
    created_at     TIMESTAMP    DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMP    DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uniq_supplier_email (email),
    CHECK (email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$')
);

/* 2.2 Customers --------------------------------------------------------- */
DROP TABLE IF EXISTS customers;
CREATE TABLE customers (
    customer_id    INT PRIMARY KEY AUTO_INCREMENT,
    customer_name  VARCHAR(100) NOT NULL,
    email          VARCHAR(150) NOT NULL,
    phone          VARCHAR(15),
    is_active      BOOLEAN      DEFAULT TRUE,
    created_at     TIMESTAMP    DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMP    DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uniq_customer_email (email),
    CHECK (email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$')
);

/* 2.3 Medicines (replaces med_storage) --------------------------------- */
DROP TABLE IF EXISTS medicines;
CREATE TABLE medicines (
    med_id         INT PRIMARY KEY,
    med_name       VARCHAR(100) NOT NULL UNIQUE,
    med_qty        INT          NOT NULL DEFAULT 0,
    reorder_level  INT          NOT NULL DEFAULT 100,
    reorder_qty    INT          NOT NULL DEFAULT 200,
    supplier_id    INT,
    category       VARCHAR(50),
    is_active      BOOLEAN      DEFAULT TRUE,
    created_at     TIMESTAMP    DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMP    DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CHECK (med_qty       >= 0),
    CHECK (reorder_level >  0),
    CHECK (reorder_qty   >  0),
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id)
);

/* 2.4 Medicine Prices --------------------------------------------------- */
DROP TABLE IF EXISTS medicine_prices;
CREATE TABLE medicine_prices (
    med_id         INT PRIMARY KEY,
    unit_price     DECIMAL(10,2) NOT NULL,
    last_updated   DATE NOT NULL DEFAULT (CURDATE()),
    FOREIGN KEY (med_id) REFERENCES medicines(med_id),
    CHECK (unit_price > 0)
);

/* 2.5 Sell Orders ------------------------------------------------------- */
DROP TABLE IF EXISTS sell_orders;
CREATE TABLE sell_orders (
    sale_id            INT PRIMARY KEY AUTO_INCREMENT,
    med_id             INT           NOT NULL,
    customer_id        INT           NOT NULL,
    quantity_sold      INT           NOT NULL,
    unit_price         DECIMAL(10,2) NOT NULL,
    discount_pct       DECIMAL(5,2)  NOT NULL DEFAULT 0,
    total_sale_price   DECIMAL(10,2) GENERATED ALWAYS AS
                            (ROUND(quantity_sold * unit_price * (1 - discount_pct/100), 2)) STORED,
    sale_date          DATE          NOT NULL DEFAULT (CURDATE()),
    created_at         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    CHECK (quantity_sold > 0),
    CHECK (unit_price    > 0),
    CHECK (discount_pct >= 0 AND discount_pct <= 100),
    FOREIGN KEY (med_id)      REFERENCES medicines(med_id),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

/* 2.6 Buy Orders -------------------------------------------------------- */
DROP TABLE IF EXISTS buy_orders;
CREATE TABLE buy_orders (
    order_id           INT PRIMARY KEY AUTO_INCREMENT,
    med_id             INT           NOT NULL,
    supplier_id        INT           NOT NULL,
    order_quantity     INT           NOT NULL,
    unit_price         DECIMAL(10,2) NOT NULL,
    total_order_price  DECIMAL(10,2) GENERATED ALWAYS AS
                            (ROUND(order_quantity * unit_price, 2)) STORED,
    order_status       ENUM('Pending','Approved','Shipped','Received','Cancelled')
                        NOT NULL DEFAULT 'Pending',
    order_date         DATE          NOT NULL DEFAULT (CURDATE()),
    received_date      DATE,
    created_at         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    updated_at         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CHECK (order_quantity > 0),
    CHECK (unit_price     > 0),
    FOREIGN KEY (med_id)      REFERENCES medicines(med_id),
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id)
);

/* ----------------------------------------------------------------------------
   SECTION 3 : SAMPLE DATA (corrected)
   ---------------------------------------------------------------------------- */

/* 3.1 Suppliers — fixed double-@ email bug ------------------------------ */
INSERT INTO suppliers (supplier_name, email, phone, address) VALUES
('Shree Pharmaceuticals',  'info@shreepharma.com',       '9810012345', 'Mumbai, MH'),
('Medico Supplies',        'contact@medico.com',          '9820012345', 'Pune, MH'),
('Aarav Traders',          'support@aaravtraders.com',    '9830012345', 'Delhi, DL'),
('Kumar Medicals',         'sales@kumarmed.com',          '9840012345', 'Bengaluru, KA'),
('Pioneer Health',         'info@pioneerhealth.com',      '9850012345', 'Chennai, TN'),
('MedPlus Distributors',   'contact@medplusdist.com',     '9860012345', 'Hyderabad, TS'),
('Lakshmi Pharma',         'lakshmi.pharma@gmail.com',    '9870012345', 'Kolkata, WB'),
('Sai Medicals',           'info@saimedicals.com',        '9880012345', 'Ahmedabad, GJ'),
('Vikas HealthCare',       'contact@vikashealth.com',     '9890012345', 'Jaipur, RJ'),
('Raj Medico Solutions',   'support@rajmedico.com',       '9900012345', 'Lucknow, UP');

/* 3.2 Customers (50) — proper emails ----------------------------------- */
INSERT INTO customers (customer_name, email, phone) VALUES
('Aarav Sharma','aarav.sharma@gmail.com','9000000001'),
('Vivaan Verma','vivaan.verma@gmail.com','9000000002'),
('Aditya Singh','aditya.singh@gmail.com','9000000003'),
('Arjun Kumar','arjun.kumar@gmail.com','9000000004'),
('Krishna Gupta','krishna.gupta@gmail.com','9000000005'),
('Rohan Mehta','rohan.mehta@gmail.com','9000000006'),
('Rahul Thakur','rahul.thakur@gmail.com','9000000007'),
('Ankit Sharma','ankit.sharma@gmail.com','9000000008'),
('Saurabh Yadav','saurabh.yadav@gmail.com','9000000009'),
('Mohit Jain','mohit.jain@gmail.com','9000000010'),
('Priya Sharma','priya.sharma@gmail.com','9000000011'),
('Ananya Verma','ananya.verma@gmail.com','9000000012'),
('Sneha Gupta','sneha.gupta@gmail.com','9000000013'),
('Pooja Singh','pooja.singh@gmail.com','9000000014'),
('Neha Sharma','neha.sharma@gmail.com','9000000015'),
('Riya Kapoor','riya.kapoor@gmail.com','9000000016'),
('Kavya Jain','kavya.jain@gmail.com','9000000017'),
('Aditi Mehta','aditi.mehta@gmail.com','9000000018'),
('Simran Kaur','simran.kaur@gmail.com','9000000019'),
('Nisha Yadav','nisha.yadav@gmail.com','9000000020'),
('Manish Kumar','manish.kumar@gmail.com','9000000021'),
('Deepak Verma','deepak.verma@gmail.com','9000000022'),
('Amit Singh','amit.singh@gmail.com','9000000023'),
('Vikas Sharma','vikas.sharma@gmail.com','9000000024'),
('Nitin Gupta','nitin.gupta@gmail.com','9000000025'),
('Rakesh Yadav','rakesh.yadav@gmail.com','9000000026'),
('Sachin Kumar','sachin.kumar@gmail.com','9000000027'),
('Pankaj Thakur','pankaj.thakur@gmail.com','9000000028'),
('Ajay Mehta','ajay.mehta@gmail.com','9000000029'),
('Sunil Jain','sunil.jain@gmail.com','9000000030'),
('Shreya Sharma','shreya.sharma@gmail.com','9000000031'),
('Isha Verma','isha.verma@gmail.com','9000000032'),
('Tanya Gupta','tanya.gupta@gmail.com','9000000033'),
('Muskan Singh','muskan.singh@gmail.com','9000000034'),
('Khushi Sharma','khushi.sharma@gmail.com','9000000035'),
('Payal Kapoor','payal.kapoor@gmail.com','9000000036'),
('Megha Jain','megha.jain@gmail.com','9000000037'),
('Ritu Yadav','ritu.yadav@gmail.com','9000000038'),
('Sakshi Mehta','sakshi.mehta@gmail.com','9000000039'),
('Divya Kaur','divya.kaur@gmail.com','9000000040'),
('Harsh Sharma','harsh.sharma@gmail.com','9000000041'),
('Kunal Verma','kunal.verma@gmail.com','9000000042'),
('Yash Gupta','yash.gupta@gmail.com','9000000043'),
('Abhishek Singh','abhishek.singh@gmail.com','9000000044'),
('Varun Kumar','varun.kumar@gmail.com','9000000045'),
('Akash Mehta','akash.mehta@gmail.com','9000000046'),
('Gaurav Sharma','gaurav.sharma@gmail.com','9000000047'),
('Tarun Jain','tarun.jain@gmail.com','9000000048'),
('Naveen Yadav','naveen.yadav@gmail.com','9000000049'),
('Rohit Thakur','rohit.thakur@gmail.com','9000000050');

/* 3.3 Medicines (85) — with proper supplier_id and category ------------- */
INSERT INTO medicines (med_id, med_name, med_qty, reorder_level, reorder_qty, supplier_id, category) VALUES
(1000,'Paracetamol',150,100,200,1,'Analgesic'),
(1001,'Ibuprofen',200,100,200,1,'Analgesic'),
(1002,'Amoxicillin',120,100,200,2,'Antibiotic'),
(1003,'Aspirin',180,100,200,1,'Analgesic'),
(1004,'Metformin',220,100,200,3,'Antidiabetic'),
(1005,'Lisinopril',130,100,200,4,'Antihypertensive'),
(1006,'Atorvastatin',250,100,200,5,'Statin'),
(1007,'Omeprazole',170,100,200,6,'PPI'),
(1008,'Hydrochlorothiazide',140,100,200,4,'Diuretic'),
(1009,'Albuterol',190,100,200,7,'Bronchodilator'),
(1010,'Simvastatin',210,100,200,5,'Statin'),
(1011,'Zolpidem',160,100,200,8,'Sedative'),
(1012,'Gabapentin',190,100,200,7,'Anticonvulsant'),
(1013,'Prednisone',130,100,200,2,'Corticosteroid'),
(1014,'Furosemide',175,100,200,4,'Diuretic'),
(1015,'Warfarin',140,100,200,3,'Anticoagulant'),
(1016,'Metoprolol',195,100,200,4,'Beta-blocker'),
(1017,'Hydrocodone',155,100,200,7,'Analgesic'),
(1018,'Citalopram',170,100,200,8,'Antidepressant'),
(1019,'Levothyroxine',240,100,200,3,'Thyroid'),
(1020,'Doxycycline',160,100,200,2,'Antibiotic'),
(1021,'Clonazepam',150,100,200,8,'Anticonvulsant'),
(1022,'Folic Acid',190,100,200,6,'Supplement'),
(1023,'Amlodipine',180,100,200,4,'Antihypertensive'),
(1024,'Tramadol',170,100,200,7,'Analgesic'),
(1025,'Losartan',200,100,200,4,'Antihypertensive'),
(1026,'Hydralazine',155,100,200,4,'Antihypertensive'),
(1027,'Spironolactone',140,100,200,4,'Diuretic'),
(1028,'Pregabalin',175,100,200,7,'Anticonvulsant'),
(1029,'Tamsulosin',165,100,200,8,'Alpha-blocker'),
(1030,'Metronidazole',190,100,200,2,'Antibiotic'),
(1031,'Ranitidine',150,100,200,6,'H2-blocker'),
(1032,'Sildenafil',210,100,200,5,'PDE5-inhibitor'),
(1033,'Venlafaxine',175,100,200,8,'Antidepressant'),
(1034,'Diltiazem',160,100,200,4,'CCB'),
(1035,'Azithromycin',180,100,200,2,'Antibiotic'),
(1036,'Cetirizine',220,100,200,6,'Antihistamine'),
(1037,'Pantoprazole',190,100,200,6,'PPI'),
(1038,'Montelukast',170,100,200,7,'Anti-asthma'),
(1039,'Ciprofloxacin',160,100,200,2,'Antibiotic'),
(1040,'Diclofenac',210,100,200,1,'Analgesic'),
(1041,'Domperidone',175,100,200,6,'Antiemetic'),
(1042,'Ondansetron',200,100,200,6,'Antiemetic'),
(1043,'Rabeprazole',185,100,200,6,'PPI'),
(1044,'Telmisartan',195,100,200,4,'Antihypertensive'),
(1045,'Rosuvastatin',230,100,200,5,'Statin'),
(1046,'Glimepiride',180,100,200,3,'Antidiabetic'),
(1047,'Gliclazide',170,100,200,3,'Antidiabetic'),
(1048,'Pioglitazone',160,100,200,3,'Antidiabetic'),
(1049,'Linagliptin',150,100,200,3,'Antidiabetic'),
(1050,'Vildagliptin',165,100,200,3,'Antidiabetic'),
(1051,'Teneligliptin',175,100,200,3,'Antidiabetic'),
(1052,'Empagliflozin',190,100,200,3,'Antidiabetic'),
(1053,'Dapagliflozin',180,100,200,3,'Antidiabetic'),
(1054,'Canagliflozin',160,100,200,3,'Antidiabetic'),
(1055,'Bisoprolol',170,100,200,4,'Beta-blocker'),
(1056,'Carvedilol',180,100,200,4,'Beta-blocker'),
(1057,'Nebivolol',175,100,200,4,'Beta-blocker'),
(1058,'Ramipril',190,100,200,4,'ACE-inhibitor'),
(1059,'Enalapril',165,100,200,4,'ACE-inhibitor'),
(1060,'Perindopril',155,100,200,4,'ACE-inhibitor'),
(1061,'Valsartan',200,100,200,4,'ARB'),
(1062,'Olmesartan',180,100,200,4,'ARB'),
(1063,'Irbesartan',170,100,200,4,'ARB'),
(1064,'Candesartan',160,100,200,4,'ARB'),
(1065,'Clopidogrel',220,100,200,3,'Antiplatelet'),
(1066,'Ticagrelor',150,100,200,3,'Antiplatelet'),
(1067,'Prasugrel',140,100,200,3,'Antiplatelet'),
(1068,'Nitroglycerin',130,100,200,3,'Vasodilator'),
(1069,'Isosorbide',145,100,200,3,'Vasodilator'),
(1070,'Levofloxacin',190,100,200,2,'Antibiotic'),
(1071,'Moxifloxacin',160,100,200,2,'Antibiotic'),
(1072,'Ofloxacin',170,100,200,2,'Antibiotic'),
(1073,'Norfloxacin',180,100,200,2,'Antibiotic'),
(1074,'Fluconazole',200,100,200,2,'Antifungal'),
(1075,'Itraconazole',150,100,200,2,'Antifungal'),
(1076,'Ketoconazole',140,100,200,2,'Antifungal'),
(1077,'Terbinafine',160,100,200,2,'Antifungal'),
(1078,'Acyclovir',175,100,200,2,'Antiviral'),
(1079,'Valacyclovir',165,100,200,2,'Antiviral'),
(1080,'Oseltamivir',155,100,200,2,'Antiviral'),
(1081,'Loratadine',210,100,200,6,'Antihistamine'),
(1082,'Fexofenadine',190,100,200,6,'Antihistamine'),
(1083,'Levocetirizine',180,100,200,6,'Antihistamine'),
(1084,'Desloratadine',170,100,200,6,'Antihistamine');

/* 3.4 Medicine prices (85) --------------------------------------------- */
INSERT INTO medicine_prices (med_id, unit_price) VALUES
(1000,2.50),(1001,3.00),(1002,8.50),(1003,2.00),(1004,4.50),
(1005,6.00),(1006,7.50),(1007,5.50),(1008,4.00),(1009,9.50),
(1010,7.00),(1011,12.00),(1012,10.50),(1013,3.50),(1014,4.50),
(1015,8.00),(1016,5.50),(1017,15.00),(1018,6.50),(1019,4.00),
(1020,7.50),(1021,11.00),(1022,2.50),(1023,5.00),(1024,13.00),
(1025,6.50),(1026,5.50),(1027,7.00),(1028,14.00),(1029,8.50),
(1030,5.00),(1031,4.50),(1032,18.00),(1033,9.00),(1034,7.50),
(1035,10.00),(1036,3.00),(1037,6.50),(1038,8.00),(1039,9.50),
(1040,4.50),(1041,5.50),(1042,7.50),(1043,6.00),(1044,8.50),
(1045,9.00),(1046,4.50),(1047,5.00),(1048,6.50),(1049,14.00),
(1050,13.50),(1051,12.50),(1052,18.00),(1053,17.50),(1054,19.00),
(1055,6.00),(1056,7.00),(1057,8.00),(1058,5.50),(1059,5.00),
(1060,6.50),(1061,8.50),(1062,9.00),(1063,8.00),(1064,7.50),
(1065,12.00),(1066,20.00),(1067,18.00),(1068,4.00),(1069,5.00),
(1070,11.00),(1071,13.00),(1072,8.50),(1073,7.50),(1074,9.00),
(1075,15.00),(1076,6.50),(1077,12.00),(1078,10.00),(1079,14.00),
(1080,16.00),(1081,4.00),(1082,6.00),(1083,5.00),(1084,7.00);

/* ----------------------------------------------------------------------------
   SECTION 4 : INDEXES (hot query paths)
   ---------------------------------------------------------------------------- */
CREATE INDEX idx_med_name        ON medicines(med_name);
CREATE INDEX idx_med_category    ON medicines(category);
CREATE INDEX idx_med_supplier    ON medicines(supplier_id);
CREATE INDEX idx_sell_date       ON sell_orders(sale_date);
CREATE INDEX idx_sell_med        ON sell_orders(med_id);
CREATE INDEX idx_sell_customer   ON sell_orders(customer_id);
CREATE INDEX idx_buy_date        ON buy_orders(order_date);
CREATE INDEX idx_buy_status      ON buy_orders(order_status);
CREATE INDEX idx_buy_med         ON buy_orders(med_id);
CREATE INDEX idx_buy_supplier    ON buy_orders(supplier_id);

/* ----------------------------------------------------------------------------
   SECTION 5 : VIEWS
   ---------------------------------------------------------------------------- */

/* 5.1 Low-stock view ---------------------------------------------------- */
DROP VIEW IF EXISTS v_low_stock;
CREATE VIEW v_low_stock AS
SELECT
    m.med_id,
    m.med_name,
    m.med_qty,
    m.reorder_level,
    m.reorder_qty,
    CASE
        WHEN m.med_qty = 0                          THEN 'OUT OF STOCK'
        WHEN m.med_qty < m.reorder_level            THEN 'REORDER NOW'
        WHEN m.med_qty < m.reorder_level * 1.5      THEN 'WATCH'
        ELSE 'OK'
    END AS stock_status
FROM medicines m
WHERE m.is_active = TRUE
  AND m.med_qty < m.reorder_level * 1.5;

/* 5.2 Sales summary (per medicine) ------------------------------------- */
DROP VIEW IF EXISTS v_sales_summary;
CREATE VIEW v_sales_summary AS
SELECT
    m.med_id,
    m.med_name,
    m.category,
    COUNT(s.sale_id)                           AS total_sales_count,
    COALESCE(SUM(s.quantity_sold),0)           AS total_qty_sold,
    COALESCE(SUM(s.total_sale_price),0)        AS total_revenue,
    COALESCE(AVG(s.total_sale_price),0)        AS avg_sale_value,
    MAX(s.sale_date)                           AS last_sold_on
FROM medicines m
LEFT JOIN sell_orders s ON s.med_id = m.med_id
GROUP BY m.med_id, m.med_name, m.category;

/* 5.3 Top 10 medicines by revenue -------------------------------------- */
DROP VIEW IF EXISTS v_top_medicines;
CREATE VIEW v_top_medicines AS
SELECT
    med_id, med_name, category,
    total_qty_sold, total_revenue,
    RANK() OVER (ORDER BY total_revenue DESC) AS revenue_rank
FROM v_sales_summary
WHERE total_sales_count > 0;

/* 5.4 Supplier summary -------------------------------------------------- */
DROP VIEW IF EXISTS v_supplier_summary;
CREATE VIEW v_supplier_summary AS
SELECT
    s.supplier_id,
    s.supplier_name,
    COUNT(DISTINCT m.med_id)                    AS medicines_supplied,
    COUNT(DISTINCT b.order_id)                  AS total_orders,
    COALESCE(SUM(b.total_order_price),0)        AS total_order_value,
    SUM(CASE WHEN b.order_status = 'Pending'    THEN 1 ELSE 0 END) AS pending_orders,
    SUM(CASE WHEN b.order_status = 'Received'   THEN 1 ELSE 0 END) AS received_orders
FROM suppliers s
LEFT JOIN medicines  m ON m.supplier_id = s.supplier_id
LEFT JOIN buy_orders b ON b.supplier_id = s.supplier_id
GROUP BY s.supplier_id, s.supplier_name;

/* 5.5 Customer spend summary ------------------------------------------- */
DROP VIEW IF EXISTS v_customer_summary;
CREATE VIEW v_customer_summary AS
SELECT
    c.customer_id,
    c.customer_name,
    c.email,
    COUNT(s.sale_id)                       AS total_orders,
    COALESCE(SUM(s.total_sale_price),0)    AS lifetime_value,
    MAX(s.sale_date)                       AS last_purchase_date
FROM customers c
LEFT JOIN sell_orders s ON s.customer_id = c.customer_id
GROUP BY c.customer_id, c.customer_name, c.email;

/* ----------------------------------------------------------------------------
   SECTION 6 : FUNCTIONS
   ---------------------------------------------------------------------------- */
DROP FUNCTION IF EXISTS fn_calculate_discount;
DELIMITER $$
CREATE FUNCTION fn_calculate_discount(
    p_qty         INT,
    p_unit_price  DECIMAL(10,2)
) RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(10,2);
    DECLARE v_disc  DECIMAL(5,2);

    SET v_total = p_qty * p_unit_price;

    IF v_total >= 5000 THEN
        SET v_disc = 15.00;
    ELSEIF v_total >= 2000 THEN
        SET v_disc = 10.00;
    ELSEIF v_total >= 1000 THEN
        SET v_disc = 5.00;
    ELSEIF v_total >= 500  THEN
        SET v_disc = 2.00;
    ELSE
        SET v_disc = 0.00;
    END IF;

    RETURN v_disc;
END$$
DELIMITER ;


DROP FUNCTION IF EXISTS fn_get_monthly_revenue;
DELIMITER $$
CREATE FUNCTION fn_get_monthly_revenue(
    p_month INT,
    p_year  INT
) RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_revenue DECIMAL(12,2) DEFAULT 0;

    SELECT COALESCE(SUM(total_sale_price),0)
    INTO   v_revenue
    FROM   sell_orders
    WHERE  MONTH(sale_date) = p_month
      AND  YEAR(sale_date)  = p_year;

    RETURN v_revenue;
END$$
DELIMITER ;


DROP FUNCTION IF EXISTS fn_get_stock_status;
DELIMITER $$
CREATE FUNCTION fn_get_stock_status(p_med_id INT)
RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
    DECLARE v_qty           INT;
    DECLARE v_reorder_level INT;
    DECLARE v_status        VARCHAR(20);

    SELECT med_qty, reorder_level
    INTO   v_qty,    v_reorder_level
    FROM   medicines
    WHERE  med_id = p_med_id;

    IF v_qty IS NULL THEN
        SET v_status = 'NOT FOUND';
    ELSEIF v_qty = 0 THEN
        SET v_status = 'OUT OF STOCK';
    ELSEIF v_qty < v_reorder_level THEN
        SET v_status = 'REORDER NOW';
    ELSEIF v_qty < v_reorder_level * 1.5 THEN
        SET v_status = 'WATCH';
    ELSE
        SET v_status = 'OK';
    END IF;

    RETURN v_status;
END$$
DELIMITER ;

/* ----------------------------------------------------------------------------
   SECTION 7 : STORED PROCEDURES
   ---------------------------------------------------------------------------- */

/* 7.1 process_sale — ACID transaction: validate + insert + decrement + reorder */
DROP PROCEDURE IF EXISTS sp_process_sale;
DELIMITER $$
CREATE PROCEDURE sp_process_sale(
    IN  p_med_id       INT,
    IN  p_customer_id  INT,
    IN  p_quantity     INT,
    IN  p_unit_price   DECIMAL(10,2),
    IN  p_discount_pct DECIMAL(5,2),
    OUT p_sale_id      INT,
    OUT p_message      VARCHAR(255)
)
BEGIN
    DECLARE v_available    INT;
    DECLARE v_mprice       DECIMAL(10,2);
    DECLARE v_auto_disc    DECIMAL(5,2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = CONCAT('Sale failed: ', SQLSTATE, ' - ', SQLERRM);
        SET p_sale_id = 0;
    END;

    /* business-rule validations */
    IF p_quantity <= 0 THEN
        SET p_message = 'Quantity must be > 0';
        SET p_sale_id = 0;
        LEAVE proc;
    END IF;

    SELECT med_qty INTO v_available
    FROM medicines WHERE med_id = p_med_id;

    IF v_available IS NULL THEN
        SET p_message = 'Medicine not found';
        SET p_sale_id = 0;
        LEAVE proc;
    END IF;

    IF p_quantity > v_available THEN
        SET p_message = 'Insufficient stock';
        SET p_sale_id = 0;
        LEAVE proc;
    END IF;

    SELECT unit_price INTO v_mprice
    FROM medicine_prices WHERE med_id = p_med_id;

    IF p_unit_price < v_mprice THEN
        SET p_message = 'Selling price below MRP';
        SET p_sale_id = 0;
        LEAVE proc;
    END IF;

    /* auto discount if caller passes NULL */
    IF p_discount_pct IS NULL THEN
        SET v_auto_disc = fn_calculate_discount(p_quantity, p_unit_price);
    ELSE
        SET v_auto_disc = p_discount_pct;
    END IF;

    /* ACID transaction */
    START TRANSACTION;

    INSERT INTO sell_orders
        (med_id, customer_id, quantity_sold, unit_price, discount_pct, sale_date)
    VALUES
        (p_med_id, p_customer_id, p_quantity, p_unit_price, v_auto_disc, CURDATE());

    SET p_sale_id = LAST_INSERT_ID();

    UPDATE medicines
    SET    med_qty = med_qty - p_quantity
    WHERE  med_id  = p_med_id;

    COMMIT;

    SET p_message = CONCAT('Sale recorded. Sale ID: ', p_sale_id,
                           '. Discount applied: ', v_auto_disc, '%');
END$$
DELIMITER ;


/* 7.2 sp_receive_buy_order — mark order received, restock, update price */
DROP PROCEDURE IF EXISTS sp_receive_buy_order;
DELIMITER $$
CREATE PROCEDURE sp_receive_buy_order(
    IN  p_order_id INT,
    OUT p_message  VARCHAR(255)
)
BEGIN
    DECLARE v_med_id      INT;
    DECLARE v_qty         INT;
    DECLARE v_unit_price  DECIMAL(10,2);
    DECLARE v_status      VARCHAR(20);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = CONCAT('Receive failed: ', SQLSTATE);
    END;

    SELECT med_id, order_quantity, unit_price, order_status
    INTO   v_med_id, v_qty,         v_unit_price, v_status
    FROM   buy_orders
    WHERE  order_id = p_order_id;

    IF v_status IS NULL THEN
        SET p_message = 'Order not found';
        LEAVE proc;
    END IF;

    IF v_status = 'Received' THEN
        SET p_message = 'Order already received';
        LEAVE proc;
    END IF;

    START TRANSACTION;

    UPDATE buy_orders
    SET    order_status   = 'Received',
           received_date  = CURDATE()
    WHERE  order_id       = p_order_id;

    UPDATE medicines
    SET    med_qty = med_qty + v_qty
    WHERE  med_id  = v_med_id;

    UPDATE medicine_prices
    SET    unit_price   = v_unit_price,
           last_updated = CURDATE()
    WHERE  med_id       = v_med_id;

    COMMIT;
    SET p_message = CONCAT('Order ', p_order_id, ' received. Restocked ', v_qty, ' units.');
END$$
DELIMITER ;


/* 7.3 sp_generate_monthly_report — comprehensive monthly analytics */
DROP PROCEDURE IF EXISTS sp_generate_monthly_report;
DELIMITER $$
CREATE PROCEDURE sp_generate_monthly_report(IN p_month INT, IN p_year INT)
BEGIN
    SELECT '===== MONTHLY SALES REPORT =====' AS report_header;

    /* KPI block */
    SELECT
        p_year  AS report_year,
        p_month AS report_month,
        COUNT(*)                                  AS total_transactions,
        COALESCE(SUM(total_sale_price),0)         AS gross_revenue,
        COALESCE(AVG(total_sale_price),0)         AS avg_order_value,
        COALESCE(SUM(quantity_sold),0)            AS total_units_sold
    FROM sell_orders
    WHERE MONTH(sale_date) = p_month
      AND YEAR(sale_date)  = p_year;

    /* Top 5 medicines for the month */
    SELECT
        m.med_name,
        COUNT(s.sale_id)                  AS sales_count,
        SUM(s.quantity_sold)              AS qty_sold,
        SUM(s.total_sale_price)           AS revenue,
        RANK() OVER (ORDER BY SUM(s.total_sale_price) DESC) AS monthly_rank
    FROM sell_orders s
    JOIN medicines m ON m.med_id = s.med_id
    WHERE MONTH(s.sale_date) = p_month
      AND YEAR(s.sale_date)  = p_year
    GROUP BY m.med_name
    ORDER BY revenue DESC
    LIMIT 5;

    /* Top 5 customers for the month */
    SELECT
        c.customer_name,
        COUNT(s.sale_id)                  AS orders,
        SUM(s.total_sale_price)           AS spend
    FROM sell_orders s
    JOIN customers c ON c.customer_id = s.customer_id
    WHERE MONTH(s.sale_date) = p_month
      AND YEAR(s.sale_date)  = p_year
    GROUP BY c.customer_name
    ORDER BY spend DESC
    LIMIT 5;

    /* Low-stock alerts as of today */
    SELECT med_id, med_name, med_qty, reorder_level
    FROM medicines
    WHERE med_qty < reorder_level
    ORDER BY med_qty ASC;
END$$
DELIMITER ;


/* 7.4 sp_replenish_low_stock — bulk-create buy orders for all low-stock items */
DROP PROCEDURE IF EXISTS sp_replenish_low_stock;
DELIMITER $$
CREATE PROCEDURE sp_replenish_low_stock(OUT p_created INT)
BEGIN
    DECLARE v_count INT DEFAULT 0;

    INSERT INTO buy_orders (med_id, supplier_id, order_quantity, unit_price, order_status, order_date)
    SELECT
        m.med_id,
        m.supplier_id,
        m.reorder_qty,
        mp.unit_price,
        'Pending',
        CURDATE()
    FROM medicines m
    JOIN medicine_prices mp ON mp.med_id = m.med_id
    WHERE m.med_qty < m.reorder_level
      AND m.is_active = TRUE;

    SET p_created = ROW_COUNT();
END$$
DELIMITER ;

/* ----------------------------------------------------------------------------
   SECTION 8 : TRIGGERS (fixed)
   ---------------------------------------------------------------------------- */

/* 8.1 BEFORE INSERT: validate stock + price (one consolidated trigger) --- */
DROP TRIGGER IF EXISTS trg_sell_orders_before_insert;
DELIMITER $$
CREATE TRIGGER trg_sell_orders_before_insert
BEFORE INSERT ON sell_orders
FOR EACH ROW
BEGIN
    DECLARE v_available INT;
    DECLARE v_mprice    DECIMAL(10,2);

    /* price cannot be below MRP */
    SELECT unit_price INTO v_mprice
    FROM medicine_prices
    WHERE med_id = NEW.med_id;

    IF NEW.unit_price < v_mprice THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Selling price cannot be less than medicine MRP';
    END IF;

    /* stock must be sufficient */
    SELECT med_qty INTO v_available
    FROM medicines
    WHERE med_id = NEW.med_id;

    IF NEW.quantity_sold > v_available THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Insufficient stock for requested quantity';
    END IF;

    IF NEW.quantity_sold <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Quantity sold must be positive';
    END IF;
END$$
DELIMITER ;


/* 8.2 AFTER INSERT: decrement stock after a sale ------------------------ */
DROP TRIGGER IF EXISTS trg_sell_orders_after_insert;
DELIMITER $$
CREATE TRIGGER trg_sell_orders_after_insert
AFTER INSERT ON sell_orders
FOR EACH ROW
BEGIN
    UPDATE medicines
    SET    med_qty = med_qty - NEW.quantity_sold
    WHERE  med_id  = NEW.med_id;
END$$
DELIMITER ;


/* 8.3 AFTER UPDATE: auto-create buy order when stock drops below reorder --
   (uses the medicine's own supplier_id + reorder_qty, no hardcoding) ----- */
DROP TRIGGER IF EXISTS trg_medicines_after_update;
DELIMITER $$
CREATE TRIGGER trg_medicines_after_update
AFTER UPDATE ON medicines
FOR EACH ROW
BEGIN
    DECLARE v_existing_pending INT;
    DECLARE v_unit_price       DECIMAL(10,2);

    IF NEW.med_qty < NEW.reorder_level
       AND OLD.med_qty >= NEW.reorder_level
       AND NEW.is_active = TRUE THEN

        /* avoid duplicate pending orders for the same medicine */
        SELECT COUNT(*) INTO v_existing_pending
        FROM buy_orders
        WHERE med_id       = NEW.med_id
          AND order_status = 'Pending';

        IF v_existing_pending = 0 AND NEW.supplier_id IS NOT NULL THEN
            SELECT unit_price INTO v_unit_price
            FROM medicine_prices
            WHERE med_id = NEW.med_id;

            INSERT INTO buy_orders
                (med_id, supplier_id, order_quantity, unit_price, order_status, order_date)
            VALUES
                (NEW.med_id, NEW.supplier_id, NEW.reorder_qty,
                 v_unit_price, 'Pending', CURDATE());
        END IF;
    END IF;
END$$
DELIMITER ;

/* ----------------------------------------------------------------------------
   SECTION 9 : DEMO / TRANSACTION EXAMPLES
   ---------------------------------------------------------------------------- */

/* Demo 1: process a sale via stored procedure (auto discount + ACID) */
CALL sp_process_sale(
    1000,                       /* med_id  : Paracetamol      */
    3,                          /* customer_id                 */
    50,                         /* quantity                    */
    3.00,                       /* unit_price (above MRP 2.50) */
    NULL,                       /* auto-discount               */
    @sale_id, @msg
);
SELECT @sale_id AS sale_id, @msg AS message;

/* Demo 2: bulk replenish all low-stock items */
CALL sp_replenish_low_stock(@created);
SELECT @created AS orders_created;

/* Demo 3: receive a buy order (restock) */
-- CALL sp_receive_buy_order(1, @msg);
-- SELECT @msg;

/* Demo 4: monthly report */
-- CALL sp_generate_monthly_report(MONTH(CURDATE()), YEAR(CURDATE()));

/* ----------------------------------------------------------------------------
   SECTION 10 : ANALYTICAL QUERIES (resume highlights)
   ---------------------------------------------------------------------------- */

/* 10.1 Top 10 medicines by all-time revenue (with rank) ----------------- */
SELECT * FROM v_top_medicines LIMIT 10;

/* 10.2 Month-over-month revenue growth ---------------------------------- */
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

/* 10.3 Category-wise revenue share -------------------------------------- */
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

/* 10.4 Supplier performance scorecard ----------------------------------- */
SELECT * FROM v_supplier_summary ORDER BY total_order_value DESC;

/* 10.5 Customer lifetime value leaderboard ------------------------------- */
SELECT
    customer_name, lifetime_value, total_orders,
    RANK() OVER (ORDER BY lifetime_value DESC) AS clv_rank
FROM v_customer_summary
WHERE total_orders > 0
ORDER BY clv_rank
LIMIT 10;

/* 10.6 Use a function in a query ---------------------------------------- */
SELECT
    med_id,
    med_name,
    med_qty,
    reorder_level,
    fn_get_stock_status(med_id) AS status
FROM medicines
WHERE is_active = TRUE
ORDER BY med_qty ASC
LIMIT 20;

/* 10.7 Use monthly-revenue function ------------------------------------- */
SELECT fn_get_monthly_revenue(MONTH(CURDATE()), YEAR(CURDATE())) AS current_month_revenue;

/* ----------------------------------------------------------------------------
   END OF SCRIPT
   -------------------------------------------------------------------------- */
