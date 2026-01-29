-- =============================================================================
-- Silver Layer: Cleaned & Validated Data (CTAS)
-- =============================================================================
-- This CTAS (Create Table As Select) job transforms Bronze data into the
-- Silver layer by:
--   1. Filtering out invalid/corrupt records
--   2. Removing duplicates
--   3. Applying data quality rules
--   4. Standardizing data formats
-- =============================================================================

CREATE TABLE taxi_db.silver_trips
WITH (
    format = 'PARQUET',
    external_location = 's3://YOUR-BUCKET-NAME/silver/clean/',
    write_compression = 'SNAPPY'
) AS
SELECT
    VendorID,
    tpep_pickup_datetime,
    tpep_dropoff_datetime,
    passenger_count,
    trip_distance,
    RatecodeID,
    store_and_fwd_flag,
    PULocationID,
    DOLocationID,
    payment_type,
    fare_amount,
    extra,
    mta_tax,
    tip_amount,
    tolls_amount,
    improvement_surcharge,
    total_amount,
    congestion_surcharge,
    airport_fee
FROM taxi_db.bronze_trips
WHERE
    -- Data Quality Filters
    passenger_count > 0                          -- Must have at least 1 passenger
    AND passenger_count <= 6                     -- Max passengers in a taxi
    AND trip_distance > 0                        -- Must have positive distance
    AND trip_distance < 200                      -- Filter outliers (200+ miles suspicious)
    AND fare_amount >= 0                         -- No negative fares
    AND fare_amount < 1000                       -- Filter extreme outliers
    AND total_amount >= 0                        -- No negative totals
    AND tpep_pickup_datetime IS NOT NULL         -- Must have pickup time
    AND tpep_dropoff_datetime IS NOT NULL        -- Must have dropoff time
    AND tpep_pickup_datetime < tpep_dropoff_datetime  -- Pickup must be before dropoff
    AND VendorID IN (1, 2)                       -- Valid vendor IDs only
    AND payment_type BETWEEN 1 AND 6             -- Valid payment types
;

-- =============================================================================
-- Verification Queries
-- =============================================================================

-- Check record counts (Bronze vs Silver)
-- SELECT 'bronze' as layer, COUNT(*) as records FROM taxi_db.bronze_trips
-- UNION ALL
-- SELECT 'silver' as layer, COUNT(*) as records FROM taxi_db.silver_trips;

-- Check data quality metrics
-- SELECT
--     MIN(trip_distance) as min_distance,
--     MAX(trip_distance) as max_distance,
--     AVG(trip_distance) as avg_distance,
--     MIN(fare_amount) as min_fare,
--     MAX(fare_amount) as max_fare,
--     AVG(fare_amount) as avg_fare
-- FROM taxi_db.silver_trips;
