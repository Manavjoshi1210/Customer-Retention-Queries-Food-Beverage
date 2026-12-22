-- ============================================================================
-- Project  : Cloud Kitchen Network - Customer Retention Analytics (Stage 1)
-- File     : 02_create_tables.sql
-- Purpose  : Create normalized schema (Regions, Outlets, Customers, Orders)
--            with Primary Keys, Foreign Keys, CHECK constraints, and indexes.
-- Dialect  : SQLite 3.45+ (ANSI-aligned; see comments for PostgreSQL/MySQL)
-- Note     : For PostgreSQL, replace DATETIME with TIMESTAMP.
-- ============================================================================

PRAGMA foreign_keys = ON;

-- Drop in reverse dependency order for safe re-runs
DROP TABLE IF EXISTS Orders;
DROP TABLE IF EXISTS Customers;
DROP TABLE IF EXISTS Outlets;
DROP TABLE IF EXISTS Regions;

-- ----------------------------------------------------------------------------
-- 1. Regions
--    Master lookup table representing geographic operating regions.
-- ----------------------------------------------------------------------------
CREATE TABLE Regions (
    region_id       INTEGER       NOT NULL,
    region_name     VARCHAR(50)   NOT NULL,
    state_cluster   VARCHAR(100)  NOT NULL,
    manager_name    VARCHAR(100)  NOT NULL,
    launch_date     DATE          NOT NULL,

    CONSTRAINT pk_regions PRIMARY KEY (region_id),
    CONSTRAINT uq_regions_name UNIQUE (region_name)
);

-- ----------------------------------------------------------------------------
-- 2. Outlets
--    The 12 cloud-kitchen outlets across the 4 operating regions.
-- ----------------------------------------------------------------------------
CREATE TABLE Outlets (
    outlet_id               INTEGER       NOT NULL,
    outlet_code             VARCHAR(15)   NOT NULL,
    outlet_name             VARCHAR(100)  NOT NULL,
    city                    VARCHAR(60)   NOT NULL,
    region_id               INTEGER       NOT NULL,
    cuisine_focus           VARCHAR(60)   NOT NULL,
    kitchen_capacity_per_hr INTEGER       NOT NULL,
    opened_date             DATE          NOT NULL,
    is_active               INTEGER       NOT NULL DEFAULT 1,

    CONSTRAINT pk_outlets PRIMARY KEY (outlet_id),
    CONSTRAINT uq_outlets_code UNIQUE (outlet_code),
    CONSTRAINT fk_outlets_region
        FOREIGN KEY (region_id) REFERENCES Regions (region_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_outlets_capacity CHECK (kitchen_capacity_per_hr > 0),
    CONSTRAINT chk_outlets_active CHECK (is_active IN (0, 1))
);

-- ----------------------------------------------------------------------------
-- 3. Customers
--    Registered customers segmented by home region and customer_type
--    to support Stage 2 segmented churn, repeat-rate, and cohort analysis.
-- ----------------------------------------------------------------------------
CREATE TABLE Customers (
    customer_id          INTEGER       NOT NULL,
    full_name            VARCHAR(100)  NOT NULL,
    email                VARCHAR(120)  NOT NULL,
    phone                VARCHAR(20)   NOT NULL,
    customer_type        VARCHAR(30)   NOT NULL,
    region_id            INTEGER       NOT NULL,
    acquisition_channel  VARCHAR(40)   NOT NULL,
    signup_date          DATE          NOT NULL,

    CONSTRAINT pk_customers PRIMARY KEY (customer_id),
    CONSTRAINT uq_customers_email UNIQUE (email),
    CONSTRAINT uq_customers_phone UNIQUE (phone),
    CONSTRAINT fk_customers_region
        FOREIGN KEY (region_id) REFERENCES Regions (region_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_customers_type
        CHECK (customer_type IN ('Individual', 'Corporate', 'Subscription')),
    CONSTRAINT chk_customers_channel
        CHECK (acquisition_channel IN (
            'Direct App',
            'Website',
            'Food Aggregator',
            'Corporate Sales',
            'Referral'
        ))
);

-- ----------------------------------------------------------------------------
-- 4. Orders
--    Transactional order fact table linking Customers and Outlets.
-- ----------------------------------------------------------------------------
CREATE TABLE Orders (
    order_id            INTEGER         NOT NULL,
    customer_id         INTEGER         NOT NULL,
    outlet_id           INTEGER         NOT NULL,
    order_timestamp     DATETIME        NOT NULL,
    order_date          DATE            NOT NULL,
    order_channel       VARCHAR(30)     NOT NULL,
    items_count         INTEGER         NOT NULL,
    order_amount        DECIMAL(10, 2)  NOT NULL,
    discount_amount     DECIMAL(10, 2)  NOT NULL DEFAULT 0.00,
    net_amount          DECIMAL(10, 2)  NOT NULL,
    payment_method      VARCHAR(30)     NOT NULL,
    delivery_time_mins  INTEGER         NOT NULL,
    order_status        VARCHAR(20)     NOT NULL,

    CONSTRAINT pk_orders PRIMARY KEY (order_id),
    CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id) REFERENCES Customers (customer_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_orders_outlet
        FOREIGN KEY (outlet_id) REFERENCES Outlets (outlet_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_orders_channel
        CHECK (order_channel IN (
            'Direct App',
            'Website',
            'Food Aggregator',
            'Corporate Portal'
        )),
    CONSTRAINT chk_orders_items CHECK (items_count > 0),
    CONSTRAINT chk_orders_amount CHECK (order_amount > 0),
    CONSTRAINT chk_orders_discount
        CHECK (discount_amount >= 0 AND discount_amount <= order_amount),
    CONSTRAINT chk_orders_net CHECK (net_amount >= 0),
    CONSTRAINT chk_orders_net_math
        CHECK (ABS(net_amount - (order_amount - discount_amount)) < 0.01),
    CONSTRAINT chk_orders_payment
        CHECK (payment_method IN (
            'UPI',
            'Credit Card',
            'Debit Card',
            'Wallet',
            'Corporate Invoice'
        )),
    CONSTRAINT chk_orders_delivery_time CHECK (delivery_time_mins > 0),
    CONSTRAINT chk_orders_status
        CHECK (order_status IN ('Completed', 'Cancelled', 'Refunded'))
);

-- ----------------------------------------------------------------------------
-- Indexes to optimize foreign key joins and Stage 2 retention/cohort queries
-- ----------------------------------------------------------------------------
CREATE INDEX idx_outlets_region         ON Outlets (region_id);
CREATE INDEX idx_customers_region       ON Customers (region_id);
CREATE INDEX idx_customers_type_region  ON Customers (customer_type, region_id);
CREATE INDEX idx_customers_signup_date  ON Customers (signup_date);
CREATE INDEX idx_orders_customer_date   ON Orders (customer_id, order_date);
CREATE INDEX idx_orders_outlet_date     ON Orders (outlet_id, order_date);
CREATE INDEX idx_orders_date_status     ON Orders (order_date, order_status);
