-- ERP Desktop Application — Full Database Schema
-- Generated for Advanced Programming Applications 2026
-- Domain: Multi-Branch Retail / Warehouse

CREATE DATABASE IF NOT EXISTS erp_system;
USE erp_system;

-- ═══════════════════════════════════════════
-- M1 — Core Infrastructure & Admin
-- ═══════════════════════════════════════════

-- Stores all branch locations managed by the admin
CREATE TABLE branches (
    branch_id    INT AUTO_INCREMENT PRIMARY KEY,
    name         VARCHAR(100) NOT NULL,
    address      VARCHAR(255),
    phone        VARCHAR(20),
    manager_id   INT,
    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- System roles: Admin, Branch Manager, Cashier
CREATE TABLE roles (
    role_id      INT AUTO_INCREMENT PRIMARY KEY,
    role_name    VARCHAR(50) NOT NULL UNIQUE,
    description  VARCHAR(255)
);

-- All system users with hashed passwords and role assignments
CREATE TABLE users (
    user_id      INT AUTO_INCREMENT PRIMARY KEY,
    username     VARCHAR(50) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    full_name    VARCHAR(100),
    email        VARCHAR(100),
    role_id      INT NOT NULL,
    branch_id    INT,
    is_active    TINYINT(1) DEFAULT 1,
    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (role_id) REFERENCES roles(role_id),
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id)
);

-- Stores the AI-generated weekly summary reports per branch
CREATE TABLE weekly_ai_reports (
    report_id    INT AUTO_INCREMENT PRIMARY KEY,
    branch_id    INT,
    report_week  DATE NOT NULL,
    summary_text TEXT,
    low_stock_products  TEXT,
    fast_moving_products TEXT,
    generated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id)
);

-- ═══════════════════════════════════════════
-- M2 — Inventory & QR Code System
-- ═══════════════════════════════════════════

-- Product categories (Dairy, Beverages, Snacks, etc.)
CREATE TABLE categories (
    category_id   INT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(100) NOT NULL,
    description   VARCHAR(255)
);

-- Master product catalog with QR code reference
CREATE TABLE products (
    product_id    INT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(150) NOT NULL,
    barcode       VARCHAR(50) UNIQUE,
    qr_code_path  VARCHAR(255),
    category_id   INT,
    unit          VARCHAR(30),
    wholesale_price DECIMAL(10,2),
    retail_price  DECIMAL(10,2),
    reorder_level INT DEFAULT 10,
    description   VARCHAR(255),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (category_id) REFERENCES categories(category_id)
);

-- Current stock levels per product per branch
CREATE TABLE inventory (
    inventory_id  INT AUTO_INCREMENT PRIMARY KEY,
    branch_id     INT NOT NULL,
    product_id    INT NOT NULL,
    quantity      INT DEFAULT 0,
    expiry_date   DATE,
    last_updated  DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id),
    UNIQUE KEY uq_branch_product (branch_id, product_id)
);

-- Log of every stock in/out movement per branch
CREATE TABLE stock_movements (
    movement_id   INT AUTO_INCREMENT PRIMARY KEY,
    branch_id     INT NOT NULL,
    product_id    INT NOT NULL,
    movement_type ENUM('IN','OUT','ADJUSTMENT') NOT NULL,
    quantity      INT NOT NULL,
    reference_id  INT,
    notes         VARCHAR(255),
    moved_by      INT,
    moved_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id),
    FOREIGN KEY (moved_by) REFERENCES users(user_id)
);

-- Auto-generated alerts for products expiring within 7 days
CREATE TABLE expiry_alerts (
    alert_id      INT AUTO_INCREMENT PRIMARY KEY,
    branch_id     INT NOT NULL,
    product_id    INT NOT NULL,
    expiry_date   DATE NOT NULL,
    days_remaining INT,
    status        ENUM('PENDING','ACKNOWLEDGED','RESOLVED') DEFAULT 'PENDING',
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- Records daily cycle count results and schedules
CREATE TABLE cycle_count_log (
    count_id      INT AUTO_INCREMENT PRIMARY KEY,
    branch_id     INT NOT NULL,
    product_id    INT NOT NULL,
    count_date    DATE NOT NULL,
    expected_qty  INT,
    counted_qty   INT,
    discrepancy   INT GENERATED ALWAYS AS (counted_qty - expected_qty) STORED,
    counted_by    INT,
    notes         VARCHAR(255),
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id),
    FOREIGN KEY (counted_by) REFERENCES users(user_id)
);

-- ═══════════════════════════════════════════
-- M3 — Pricing & Analytics
-- ═══════════════════════════════════════════

-- Stores all AI-suggested prices for products over time
CREATE TABLE pricing_history (
    pricing_id       INT AUTO_INCREMENT PRIMARY KEY,
    product_id       INT NOT NULL,
    branch_id        INT,
    wholesale_price  DECIMAL(10,2),
    quantity         INT,
    suggested_price  DECIMAL(10,2),
    applied_price    DECIMAL(10,2),
    ai_reasoning     TEXT,
    suggested_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    suggested_by     INT,
    FOREIGN KEY (product_id) REFERENCES products(product_id),
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (suggested_by) REFERENCES users(user_id)
);

-- Monthly analytics snapshot: slow movers, fast movers, loss products
CREATE TABLE product_analytics (
    analytics_id  INT AUTO_INCREMENT PRIMARY KEY,
    branch_id     INT NOT NULL,
    product_id    INT NOT NULL,
    month         DATE NOT NULL,
    total_sold    INT DEFAULT 0,
    total_revenue DECIMAL(10,2) DEFAULT 0,
    total_cost    DECIMAL(10,2) DEFAULT 0,
    profit        DECIMAL(10,2) DEFAULT 0,
    classification ENUM('FAST_MOVER','SLOW_MOVER','LOSS_MAKER','NORMAL') DEFAULT 'NORMAL',
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- ═══════════════════════════════════════════
-- M4 — Cashier, Transactions & Socket
-- ═══════════════════════════════════════════

-- Header record for each POS sale (one row per checkout)
CREATE TABLE transactions (
    transaction_id  INT AUTO_INCREMENT PRIMARY KEY,
    branch_id       INT NOT NULL,
    cashier_id      INT NOT NULL,
    total_amount    DECIMAL(10,2) NOT NULL,
    discount_amount DECIMAL(10,2) DEFAULT 0,
    final_amount    DECIMAL(10,2) NOT NULL,
    payment_method  ENUM('CASH','CARD','WALLET') DEFAULT 'CASH',
    status          ENUM('COMPLETED','REFUNDED','VOIDED') DEFAULT 'COMPLETED',
    transaction_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (cashier_id) REFERENCES users(user_id)
);

-- Line items for each transaction (products sold per sale)
CREATE TABLE transaction_items (
    item_id         INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id  INT NOT NULL,
    product_id      INT NOT NULL,
    quantity        INT NOT NULL,
    unit_price      DECIMAL(10,2) NOT NULL,
    subtotal        DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (transaction_id) REFERENCES transactions(transaction_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- Daily financial totals per branch (revenue, expenses, profit)
CREATE TABLE financial_summary (
    summary_id    INT AUTO_INCREMENT PRIMARY KEY,
    branch_id     INT NOT NULL,
    summary_date  DATE NOT NULL,
    total_revenue DECIMAL(10,2) DEFAULT 0,
    total_cost    DECIMAL(10,2) DEFAULT 0,
    total_profit  DECIMAL(10,2) DEFAULT 0,
    transaction_count INT DEFAULT 0,
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    UNIQUE KEY uq_branch_date (branch_id, summary_date)
);

-- Log of all socket events sent from branches to admin server
CREATE TABLE socket_event_log (
    event_id      INT AUTO_INCREMENT PRIMARY KEY,
    branch_id     INT NOT NULL,
    event_type    ENUM('TRANSACTION_SYNC','INVENTORY_UPDATE','ALERT') NOT NULL,
    payload       TEXT,
    received_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    status        ENUM('RECEIVED','PROCESSED','FAILED') DEFAULT 'RECEIVED',
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id)
);

