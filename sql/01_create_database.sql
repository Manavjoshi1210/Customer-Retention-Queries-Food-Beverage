-- ============================================================================
-- Project  : Cloud Kitchen Network - Customer Retention Analytics (Stage 1)
-- File     : 01_create_database.sql
-- Purpose  : Create the `cloud_kitchen` database and configure integrity rules
-- Dialect  : Standard SQL (MySQL / SQL Server) with SQLite & PostgreSQL notes
-- ============================================================================

-- ----------------------------------------------------------------------------
-- OPTION A: MySQL / MariaDB
-- ----------------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS cloud_kitchen
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE cloud_kitchen;

-- ----------------------------------------------------------------------------
-- OPTION B: PostgreSQL (run from a connected session such as psql)
-- ----------------------------------------------------------------------------
-- CREATE DATABASE cloud_kitchen
--     WITH ENCODING = 'UTF8';
-- \c cloud_kitchen

-- ----------------------------------------------------------------------------
-- OPTION C: SQLite (used for local execution in this project: cloud_kitchen.db)
-- SQLite does not have a server-level `CREATE DATABASE` command.
-- Creating/opening the file `cloud_kitchen.db` creates the database, and the
-- PRAGMA below enforces foreign key constraints on the connection:
--
--   sqlite3 cloud_kitchen.db
--   PRAGMA foreign_keys = ON;
--   .read sql/02_create_tables.sql
--   .read sql/03_load_data.sql
--   .read sql/04_verify_data.sql
-- ----------------------------------------------------------------------------
