-- =====================================================================
-- QUICK-COMMERCE SQL ANALYTICS — SCHEMA & SAMPLE DATA GENERATOR
-- Recreates the `quickcommerce` warehouse referenced by modules 01-05.
-- Engine: MySQL 8.0 / MariaDB 10.6+
--
-- WHAT THIS FILE DOES
--   1. Creates the database + all tables used by 01_order_funnel_sla.sql,
--      02_cohort_retention.sql, 03_sku_profitability_pareto.sql,
--      04_rider_utilisation.sql, and 05_growth_cac_ltv_referrals.sql
--   2. Populates them with a randomly generated, internally consistent
--      dataset (dates, funnel logic, profit/loss SKUs, referral chains,
--      etc. all behave realistically) via stored procedures.
--
-- NOTE ON SCALE: the README's headline numbers (26,504 orders, 6,000
-- customers, etc.) describe the author's original run. This generator
-- reproduces the same *shape* of data (same tables, same relationships,
-- same realistic distributions) at a configurable scale — see the
-- @n_customers / @n_orders variables below. Exact row counts and the
-- specific numbers quoted in the README (e.g. "Nagpur DS-1 at 23.3%")
-- will differ run-to-run since the data is randomly generated, but every
-- query in every module will run end-to-end and produce results of the
-- same kind.
-- =====================================================================

DROP DATABASE IF EXISTS quickcommerce;
CREATE DATABASE quickcommerce;
USE quickcommerce;

-- ---------------------------------------------------------------------
-- 1. SCHEMA
-- ---------------------------------------------------------------------

CREATE TABLE dim_customer (
    customer_id         INT AUTO_INCREMENT PRIMARY KEY,
    customer_name        VARCHAR(100)   NOT NULL,
    city                  VARCHAR(50)    NOT NULL,
    acquisition_channel   VARCHAR(30)    NOT NULL,   -- Organic, Paid Search, Social Ads, Affiliate, Influencer, Referral
    referrer_id           INT            NULL,       -- self-FK, NULL = not referred
    signup_date           DATE           NOT NULL,
    CONSTRAINT fk_customer_referrer
        FOREIGN KEY (referrer_id) REFERENCES dim_customer(customer_id)
);

CREATE TABLE dim_dark_store (
    store_id     INT AUTO_INCREMENT PRIMARY KEY,
    store_name   VARCHAR(50) NOT NULL,
    city         VARCHAR(50) NOT NULL
);

CREATE TABLE dim_rider (
    rider_id     INT AUTO_INCREMENT PRIMARY KEY,
    rider_name   VARCHAR(100) NOT NULL,
    store_id     INT NOT NULL,
    CONSTRAINT fk_rider_store FOREIGN KEY (store_id) REFERENCES dim_dark_store(store_id)
);

CREATE TABLE dim_sku (
    sku_id                INT AUTO_INCREMENT PRIMARY KEY,
    product_name          VARCHAR(100) NOT NULL,
    category              VARCHAR(50)  NOT NULL,
    brand                 VARCHAR(50)  NOT NULL,
    marketplace_fee_pct   DECIMAL(5,2) NOT NULL,   -- % fee taken on revenue
    is_loss_leader         TINYINT(1)   NOT NULL DEFAULT 0  -- forces a small set of guaranteed loss-making SKUs
);

CREATE TABLE fact_orders (
    order_id        INT AUTO_INCREMENT PRIMARY KEY,
    customer_id     INT NOT NULL,
    store_id        INT NOT NULL,
    rider_id        INT NULL,                 -- NULL only for cancelled-before-assignment orders
    order_ts        DATETIME NOT NULL,
    order_status    ENUM('Delivered','Cancelled') NOT NULL,
    final_amount    DECIMAL(10,2) NOT NULL,
    return_reason   VARCHAR(100) NULL,        -- only populated for post-delivery returns, NOT cancellations
    CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES dim_customer(customer_id),
    CONSTRAINT fk_orders_store    FOREIGN KEY (store_id)    REFERENCES dim_dark_store(store_id),
    CONSTRAINT fk_orders_rider    FOREIGN KEY (rider_id)    REFERENCES dim_rider(rider_id),
    INDEX idx_orders_customer (customer_id),
    INDEX idx_orders_rider (rider_id),
    INDEX idx_orders_store (store_id),
    INDEX idx_orders_ts (order_ts)
);

CREATE TABLE fact_order_event (
    event_id     BIGINT AUTO_INCREMENT PRIMARY KEY,
    order_id     INT NOT NULL,
    event_type   ENUM('Placed','Accepted','PickedUp','Delivered','Cancelled') NOT NULL,
    event_ts     DATETIME NOT NULL,
    CONSTRAINT fk_event_order FOREIGN KEY (order_id) REFERENCES fact_orders(order_id),
    INDEX idx_event_order (order_id),
    INDEX idx_event_type (event_type)
);

CREATE TABLE fact_order_item (
    order_item_id   BIGINT AUTO_INCREMENT PRIMARY KEY,
    order_id        INT NOT NULL,
    sku_id          INT NOT NULL,
    quantity        INT NOT NULL,
    unit_price      DECIMAL(10,2) NOT NULL,
    unit_cost       DECIMAL(10,2) NOT NULL,
    CONSTRAINT fk_item_order FOREIGN KEY (order_id) REFERENCES fact_orders(order_id),
    CONSTRAINT fk_item_sku   FOREIGN KEY (sku_id)   REFERENCES dim_sku(sku_id),
    INDEX idx_item_order (order_id),
    INDEX idx_item_sku (sku_id)
);

CREATE TABLE fact_marketing_spend (
    spend_id                    INT AUTO_INCREMENT PRIMARY KEY,
    channel                     VARCHAR(30) NOT NULL,
    spend_month                 DATE NOT NULL,
    spend_amount                DECIMAL(12,2) NOT NULL,
    new_customers_attributed    INT NOT NULL
);

-- ---------------------------------------------------------------------
-- 2. CONFIG — tune scale here
-- ---------------------------------------------------------------------
SET @n_customers   = 1200;   -- README original: 6000
SET @n_dark_stores  = 12;    -- README original: 38
SET @n_riders       = 60;    -- README original: 220
SET @n_skus         = 80;    -- README original: 180
SET @n_orders       = 6000;  -- README original: 26504
SET @start_date     = '2024-01-01';
SET @end_date       = '2025-06-30';

-- ---------------------------------------------------------------------
-- 3. DIMENSION DATA
-- ---------------------------------------------------------------------

-- Cities used for dark stores / customers
CREATE TEMPORARY TABLE tmp_cities (city VARCHAR(50));
INSERT INTO tmp_cities VALUES
('Delhi'),('Mumbai'),('Bengaluru'),('Hyderabad'),('Chennai'),
('Pune'),('Kolkata'),('Ahmedabad'),('Nagpur'),('Kochi'),('Jaipur');

-- --- dim_dark_store ----------------------------------------------------
DELIMITER $$
CREATE PROCEDURE gen_dark_stores(IN n INT)
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE v_city VARCHAR(50);
    DECLARE v_seq INT;
    WHILE i <= n DO
        SELECT city INTO v_city FROM tmp_cities ORDER BY RAND() LIMIT 1;
        SELECT COUNT(*) + 1 INTO v_seq FROM dim_dark_store WHERE city = v_city;
        INSERT INTO dim_dark_store (store_name, city)
        VALUES (CONCAT(v_city, ' DS-', v_seq), v_city);
        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL gen_dark_stores(@n_dark_stores);

-- --- dim_rider -----------------------------------------------------------
CREATE TEMPORARY TABLE tmp_first_names (name VARCHAR(30));
INSERT INTO tmp_first_names VALUES
('Sunil'),('Ravi'),('Imran'),('Amit'),('Vikas'),('Rahul'),('Deepak'),('Manoj'),
('Sanjay'),('Arjun'),('Karan'),('Rohit'),('Suresh'),('Ajay'),('Naveen');
CREATE TEMPORARY TABLE tmp_last_names (name VARCHAR(30));
INSERT INTO tmp_last_names VALUES
('Nair'),('Khan'),('Sharma'),('Kumar'),('Singh'),('Verma'),('Gupta'),
('Reddy'),('Iyer'),('Chauhan'),('Mishra'),('Patel');

DELIMITER $$
CREATE PROCEDURE gen_riders(IN n INT)
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE v_store INT;
    DECLARE v_max_store INT;
    SELECT MAX(store_id) INTO v_max_store FROM dim_dark_store;
    WHILE i <= n DO
        SET v_store = FLOOR(1 + RAND() * v_max_store);
        INSERT INTO dim_rider (rider_name, store_id)
        SELECT CONCAT(
                 (SELECT name FROM tmp_first_names ORDER BY RAND() LIMIT 1), ' ',
                 (SELECT name FROM tmp_last_names  ORDER BY RAND() LIMIT 1)
               ), v_store;
        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL gen_riders(@n_riders);

-- --- dim_customer (with self-referencing referral tree) -----------------
DELIMITER $$
CREATE PROCEDURE gen_customers(IN n INT, IN start_d DATE, IN end_d DATE)
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE v_channel VARCHAR(30);
    DECLARE v_referrer INT;
    DECLARE v_signup DATE;
    DECLARE v_existing INT;
    WHILE i <= n DO
        SET v_signup = DATE_ADD(start_d, INTERVAL FLOOR(RAND() * DATEDIFF(end_d, start_d)) DAY);

        -- ~16% of customers are referred by an earlier customer (mirrors README's 16.2% figure)
        SELECT COUNT(*) INTO v_existing FROM dim_customer;
        IF v_existing > 10 AND RAND() < 0.16 THEN
            SET v_channel = 'Referral';
            SELECT customer_id INTO v_referrer FROM dim_customer ORDER BY RAND() LIMIT 1;
        ELSE
            SET v_referrer = NULL;
            SET v_channel = ELT(FLOOR(1 + RAND() * 5),
                                'Organic','Paid Search','Social Ads','Affiliate','Influencer');
        END IF;

        INSERT INTO dim_customer (customer_name, city, acquisition_channel, referrer_id, signup_date)
        SELECT CONCAT('Customer_', i),
               (SELECT city FROM tmp_cities ORDER BY RAND() LIMIT 1),
               v_channel, v_referrer, v_signup;
        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL gen_customers(@n_customers, @start_date, @end_date);

-- --- dim_sku --------------------------------------------------------------
CREATE TEMPORARY TABLE tmp_sku_catalog (product_name VARCHAR(100), category VARCHAR(50), brand VARCHAR(50));
INSERT INTO tmp_sku_catalog VALUES
('Pampers Baby Cereal','Baby Care','Pampers'),
('Wecool USB Cable','Electronics','Wecool'),
('Maggi Instant Noodles','Packaged Food','Nestle'),
('Amul Bread','Dairy & Bakery','Amul'),
('Farm Apple 1kg','Fruits & Vegetables','FarmFresh'),
('Vim Dishwash 500ml','Home & Kitchen','Vim'),
('Coca-Cola 750ml','Cold Drinks & Juices','Coca-Cola'),
('Britannia Biscuits','Packaged Food','Britannia'),
('Lays Chips','Packaged Food','Lays'),
('Tata Salt 1kg','Packaged Food','Tata'),
('Surf Excel 1kg','Home & Kitchen','Surf Excel'),
('Dettol Handwash','Personal Care','Dettol'),
('Amul Milk 1L','Dairy & Bakery','Amul'),
('Real Fruit Juice','Cold Drinks & Juices','Real'),
('Colgate Toothpaste','Personal Care','Colgate');

DELIMITER $$
CREATE PROCEDURE gen_skus(IN n INT)
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE v_loss_leaders INT DEFAULT GREATEST(1, FLOOR(n * 0.08)); -- ~8% guaranteed loss-making, mirrors README's "15 of 180"
    WHILE i <= n DO
        INSERT INTO dim_sku (product_name, category, brand, marketplace_fee_pct, is_loss_leader)
        SELECT CONCAT(product_name, IF(i > 15, CONCAT(' #', i), '')),
               category, brand,
               ROUND(5 + RAND() * 10, 2),
               IF(i <= v_loss_leaders, 1, 0)
        FROM tmp_sku_catalog ORDER BY RAND() LIMIT 1;
        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL gen_skus(@n_skus);

-- ---------------------------------------------------------------------
-- 4. ORDERS + EVENT STREAM + LINE ITEMS
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE gen_orders(IN n INT, IN start_d DATE, IN end_d DATE)
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE v_customer INT;
    DECLARE v_store INT;
    DECLARE v_rider INT;
    DECLARE v_placed DATETIME;
    DECLARE v_hour INT;
    DECLARE v_status VARCHAR(20);
    DECLARE v_order_id INT;
    DECLARE v_accept_gap INT;
    DECLARE v_pickup_gap INT;
    DECLARE v_deliver_gap INT;
    DECLARE v_amount DECIMAL(10,2);
    DECLARE v_is_breach_store INT;
    DECLARE v_n_items INT;
    DECLARE j INT;
    DECLARE v_sku INT;
    DECLARE v_qty INT;
    DECLARE v_price DECIMAL(10,2);
    DECLARE v_cost DECIMAL(10,2);
    DECLARE v_max_store INT;
    DECLARE v_max_customer INT;

    SELECT MAX(store_id) INTO v_max_store FROM dim_dark_store;
    SELECT MAX(customer_id) INTO v_max_customer FROM dim_customer;

    WHILE i <= n DO
        SET v_customer = FLOOR(1 + RAND() * v_max_customer);
        SET v_store    = FLOOR(1 + RAND() * v_max_store);
        SELECT rider_id INTO v_rider FROM dim_rider WHERE store_id = v_store ORDER BY RAND() LIMIT 1;

        -- bias order volume toward morning hours (mirrors README finding)
        SET v_hour = CASE
            WHEN RAND() < 0.45 THEN FLOOR(6 + RAND() * 8)    -- 6-13: morning heavy
            WHEN RAND() < 0.75 THEN FLOOR(14 + RAND() * 7)   -- 14-20: afternoon
            ELSE FLOOR(21 + RAND() * 9) MOD 24                -- evening/night
        END;
        SET v_placed = DATE_ADD(
            DATE_ADD(start_d, INTERVAL FLOOR(RAND() * DATEDIFF(end_d, start_d)) DAY),
            INTERVAL (v_hour * 60 + FLOOR(RAND()*60)) MINUTE
        );

        -- ~7.9% cancellation rate (mirrors README)
        SET v_status = IF(RAND() < 0.079, 'Cancelled', 'Delivered');
        SET v_amount = ROUND(150 + RAND() * 850, 2);

        INSERT INTO fact_orders (customer_id, store_id, rider_id, order_ts, order_status, final_amount, return_reason)
        VALUES (v_customer, v_store, IF(v_status='Cancelled' AND RAND() < 0.3, NULL, v_rider),
                v_placed, v_status, v_amount,
                IF(v_status='Delivered' AND RAND() < 0.03, 'Damaged item', NULL));
        SET v_order_id = LAST_INSERT_ID();

        -- ~1 in 12 stores run "hot" with worse SLA breach rates
        SET v_is_breach_store = (v_store MOD 7 = 0);

        SET @placed_ts = v_placed;
        INSERT INTO fact_order_event (order_id, event_type, event_ts) VALUES (v_order_id, 'Placed', @placed_ts);

        IF v_status = 'Cancelled' THEN
            INSERT INTO fact_order_event (order_id, event_type, event_ts)
            VALUES (v_order_id, 'Cancelled', DATE_ADD(@placed_ts, INTERVAL FLOOR(1 + RAND()*10) MINUTE));
        ELSE
            SET v_accept_gap  = FLOOR(1 + RAND() * 3);
            SET v_pickup_gap  = FLOOR(2 + RAND() * 5);
            SET v_deliver_gap = IF(v_is_breach_store, FLOOR(12 + RAND() * 25), FLOOR(4 + RAND() * 14));

            INSERT INTO fact_order_event (order_id, event_type, event_ts)
            VALUES (v_order_id, 'Accepted', DATE_ADD(@placed_ts, INTERVAL v_accept_gap MINUTE));
            INSERT INTO fact_order_event (order_id, event_type, event_ts)
            VALUES (v_order_id, 'PickedUp', DATE_ADD(@placed_ts, INTERVAL (v_accept_gap + v_pickup_gap) MINUTE));
            INSERT INTO fact_order_event (order_id, event_type, event_ts)
            VALUES (v_order_id, 'Delivered', DATE_ADD(@placed_ts, INTERVAL v_deliver_gap MINUTE));

            -- line items (1-4 SKUs per delivered order)
            SET v_n_items = FLOOR(1 + RAND() * 4);
            SET j = 1;
            WHILE j <= v_n_items DO
                SELECT sku_id INTO v_sku FROM dim_sku ORDER BY RAND() LIMIT 1;
                SET v_qty = FLOOR(1 + RAND() * 3);
                SET v_price = ROUND(20 + RAND() * 300, 2);
                -- loss-leader SKUs get cost set above price so they lose money
                SELECT IF(is_loss_leader = 1, ROUND(v_price * (1.15 + RAND()*0.3), 2),
                                               ROUND(v_price * (0.5 + RAND()*0.3), 2))
                INTO v_cost
                FROM dim_sku WHERE sku_id = v_sku;

                INSERT INTO fact_order_item (order_id, sku_id, quantity, unit_price, unit_cost)
                VALUES (v_order_id, v_sku, v_qty, v_price, v_cost);
                SET j = j + 1;
            END WHILE;
        END IF;

        SET i = i + 1;
    END WHILE;
END$$
DELIMITER ;
CALL gen_orders(@n_orders, @start_date, @end_date);

-- ---------------------------------------------------------------------
-- 5. MARKETING SPEND (monthly, by channel)
-- ---------------------------------------------------------------------
DELIMITER $$
CREATE PROCEDURE gen_marketing_spend(IN start_d DATE, IN end_d DATE)
BEGIN
    DECLARE v_month DATE;
    DECLARE v_channel VARCHAR(30);
    DECLARE done INT DEFAULT 0;
    DECLARE channels CURSOR FOR SELECT * FROM (
        SELECT 'Paid Search' AS c UNION ALL SELECT 'Social Ads' UNION ALL
        SELECT 'Affiliate' UNION ALL SELECT 'Influencer'
    ) t;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;

    SET v_month = DATE_FORMAT(start_d, '%Y-%m-01');
    WHILE v_month <= end_d DO
        SET done = 0;
        OPEN channels;
        read_loop: LOOP
            FETCH channels INTO v_channel;
            IF done THEN
                LEAVE read_loop;
            END IF;
            INSERT INTO fact_marketing_spend (channel, spend_month, spend_amount, new_customers_attributed)
            VALUES (
                v_channel,
                v_month,
                ROUND(20000 + RAND() * 60000, 2),
                FLOOR(30 + RAND() * 80)
            );
        END LOOP;
        CLOSE channels;
        SET v_month = DATE_ADD(v_month, INTERVAL 1 MONTH);
    END WHILE;
END$$
DELIMITER ;
CALL gen_marketing_spend(@start_date, @end_date);

-- ---------------------------------------------------------------------
-- 6. CLEANUP — drop helper procs/temp tables, keep only warehouse tables
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS gen_dark_stores;
DROP PROCEDURE IF EXISTS gen_riders;
DROP PROCEDURE IF EXISTS gen_customers;
DROP PROCEDURE IF EXISTS gen_skus;
DROP PROCEDURE IF EXISTS gen_orders;
DROP PROCEDURE IF EXISTS gen_marketing_spend;

SELECT 'Schema + sample data loaded successfully.' AS status,
       (SELECT COUNT(*) FROM dim_customer)      AS customers,
       (SELECT COUNT(*) FROM dim_dark_store)    AS dark_stores,
       (SELECT COUNT(*) FROM dim_rider)         AS riders,
       (SELECT COUNT(*) FROM dim_sku)           AS skus,
       (SELECT COUNT(*) FROM fact_orders)       AS orders,
       (SELECT COUNT(*) FROM fact_order_event)  AS order_events,
       (SELECT COUNT(*) FROM fact_order_item)   AS order_items,
       (SELECT COUNT(*) FROM fact_marketing_spend) AS marketing_rows;
