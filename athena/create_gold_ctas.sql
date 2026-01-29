-- =============================================================================
-- Gold Layer: Analytics-Ready Partitioned Data (CTAS)
-- =============================================================================
-- This CTAS job creates the Gold layer optimized for analytics:
--   1. Partitioned by pickup_month for query performance
--   2. Pre-computed metrics and dimensions
--   3. Enriched with derived columns
--   4. Optimized Parquet format with SNAPPY compression
-- =============================================================================

CREATE TABLE taxi_db.gold_trips
WITH (
    format = 'PARQUET',
    external_location = 's3://YOUR-BUCKET-NAME/gold/curated/',
    write_compression = 'SNAPPY',
    partitioned_by = ARRAY['pickup_month']
) AS
SELECT
    -- Identifiers
    VendorID,
    PULocationID                                    AS pickup_location_id,
    DOLocationID                                    AS dropoff_location_id,

    -- Timestamps
    tpep_pickup_datetime                            AS pickup_datetime,
    tpep_dropoff_datetime                           AS dropoff_datetime,

    -- Trip Details
    passenger_count,
    trip_distance,

    -- Derived Time Dimensions
    date(tpep_pickup_datetime)                      AS pickup_date,
    hour(tpep_pickup_datetime)                      AS pickup_hour,
    day_of_week(tpep_pickup_datetime)               AS pickup_day_of_week,

    -- Derived Trip Metrics
    date_diff('minute',
              tpep_pickup_datetime,
              tpep_dropoff_datetime)                AS trip_duration_minutes,

    CASE
        WHEN trip_distance < 1 THEN 'short'
        WHEN trip_distance < 5 THEN 'medium'
        WHEN trip_distance < 15 THEN 'long'
        ELSE 'very_long'
    END                                             AS trip_distance_category,

    -- Fare Details
    fare_amount,
    extra,
    mta_tax,
    tip_amount,
    tolls_amount,
    improvement_surcharge,
    congestion_surcharge,
    airport_fee,
    total_amount,

    -- Derived Fare Metrics
    ROUND(tip_amount / NULLIF(fare_amount, 0) * 100, 2) AS tip_percentage,

    CASE
        WHEN payment_type = 1 THEN 'Credit Card'
        WHEN payment_type = 2 THEN 'Cash'
        WHEN payment_type = 3 THEN 'No Charge'
        WHEN payment_type = 4 THEN 'Dispute'
        WHEN payment_type = 5 THEN 'Unknown'
        WHEN payment_type = 6 THEN 'Voided Trip'
        ELSE 'Other'
    END                                             AS payment_type_desc,

    -- Rate Code Description
    CASE
        WHEN RatecodeID = 1 THEN 'Standard Rate'
        WHEN RatecodeID = 2 THEN 'JFK'
        WHEN RatecodeID = 3 THEN 'Newark'
        WHEN RatecodeID = 4 THEN 'Nassau/Westchester'
        WHEN RatecodeID = 5 THEN 'Negotiated Fare'
        WHEN RatecodeID = 6 THEN 'Group Ride'
        ELSE 'Unknown'
    END                                             AS rate_code_desc,

    -- Vendor Description
    CASE
        WHEN VendorID = 1 THEN 'Creative Mobile Technologies'
        WHEN VendorID = 2 THEN 'VeriFone Inc'
        ELSE 'Unknown'
    END                                             AS vendor_name,

    -- Partition Column (MUST BE LAST)
    month(tpep_pickup_datetime)                     AS pickup_month

FROM taxi_db.silver_trips
WHERE
    -- Additional Gold layer filters (if needed)
    total_amount > 0
;

-- =============================================================================
-- Sample Analytics Queries for Gold Layer
-- =============================================================================

-- Monthly trip summary
-- SELECT
--     pickup_month,
--     COUNT(*) as total_trips,
--     ROUND(AVG(trip_distance), 2) as avg_distance,
--     ROUND(AVG(total_amount), 2) as avg_total,
--     ROUND(AVG(tip_percentage), 2) as avg_tip_pct
-- FROM taxi_db.gold_trips
-- GROUP BY pickup_month
-- ORDER BY pickup_month;

-- Peak hours analysis
-- SELECT
--     pickup_hour,
--     COUNT(*) as trips,
--     ROUND(AVG(trip_duration_minutes), 1) as avg_duration_min
-- FROM taxi_db.gold_trips
-- GROUP BY pickup_hour
-- ORDER BY pickup_hour;

-- Payment type breakdown
-- SELECT
--     payment_type_desc,
--     COUNT(*) as trips,
--     ROUND(SUM(total_amount), 2) as total_revenue
-- FROM taxi_db.gold_trips
-- GROUP BY payment_type_desc
-- ORDER BY trips DESC;
