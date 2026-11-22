-- 1
USE master;
GO

-- 2
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = 'NusantaraRetailDW')
BEGIN
    CREATE DATABASE NusantaraRetailDW;
END
GO

-- 3
USE NusantaraRetailDW;
GO

-- 4
-- Schema ETL
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'etl')
BEGIN
    EXEC('CREATE SCHEMA etl');
END
GO

-- Schema BRONZE
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'bronze')
BEGIN
    EXEC('CREATE SCHEMA bronze');
END
GO

-- Schema SILVER
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'silver')
BEGIN
    EXEC('CREATE SCHEMA silver');
END
GO

-- Schema SILVER QUARANTINE
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'silver_quarantine')
BEGIN
    EXEC('CREATE SCHEMA silver_quarantine');
END
GO

-- Schema GOLD
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'gold')
BEGIN
    EXEC('CREATE SCHEMA gold');
END
GO

SELECT
    name AS schema_name,
    schema_id
FROM sys.schemas
WHERE name IN ('etl','bronze','silver','silver_quarantine','gold');
GO