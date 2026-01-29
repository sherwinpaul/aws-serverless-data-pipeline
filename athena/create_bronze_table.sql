-- =============================================================================
-- Bronze Layer: Raw External Table
-- =============================================================================
-- This table points to the raw Parquet files uploaded to the Bronze layer.
-- No transformations are applied - this is the source of truth for raw data.
-- =============================================================================

-- Create database if it doesn't exist
CREATE DATABASE IF NOT EXISTS taxi_db;

-- Create external table pointing to Bronze layer
CREATE EXTERNAL TABLE IF NOT EXISTS taxi_db.bronze_trips (
    VendorID                INT         COMMENT 'TPEP provider code (1=Creative Mobile, 2=VeriFone)',
    tpep_pickup_datetime    TIMESTAMP   COMMENT 'Date and time when meter was engaged',
    tpep_dropoff_datetime   TIMESTAMP   COMMENT 'Date and time when meter was disengaged',
    passenger_count         INT         COMMENT 'Number of passengers (driver entered)',
    trip_distance           DOUBLE      COMMENT 'Trip distance in miles',
    RatecodeID              INT         COMMENT 'Rate code (1=Standard, 2=JFK, 3=Newark, etc.)',
    store_and_fwd_flag      STRING      COMMENT 'Store and forward flag (Y/N)',
    PULocationID            INT         COMMENT 'Pickup TLC Taxi Zone',
    DOLocationID            INT         COMMENT 'Dropoff TLC Taxi Zone',
    payment_type            INT         COMMENT 'Payment type (1=Credit, 2=Cash, 3=No charge, etc.)',
    fare_amount             DOUBLE      COMMENT 'Time-and-distance fare in USD',
    extra                   DOUBLE      COMMENT 'Misc extras and surcharges',
    mta_tax                 DOUBLE      COMMENT 'MTA tax ($0.50)',
    tip_amount              DOUBLE      COMMENT 'Tip amount (credit card tips only)',
    tolls_amount            DOUBLE      COMMENT 'Total tolls paid',
    improvement_surcharge   DOUBLE      COMMENT 'Improvement surcharge ($0.30)',
    total_amount            DOUBLE      COMMENT 'Total amount charged to passenger',
    congestion_surcharge    DOUBLE      COMMENT 'Congestion surcharge',
    airport_fee             DOUBLE      COMMENT 'Airport fee'
)
STORED AS PARQUET
LOCATION 's3://YOUR-BUCKET-NAME/bronze/raw/'
TBLPROPERTIES (
    'classification' = 'parquet',
    'parquet.compression' = 'SNAPPY'
);

-- Verify table creation
-- SELECT COUNT(*) FROM taxi_db.bronze_trips;
