# AWS Serverless Data Engineering Pipeline

A production-grade **serverless data engineering pipeline** built on AWS, implementing the Bronze-Silver-Gold data lakehouse architecture for NYC Yellow Taxi trip data.

## Architecture

```
                                    ┌─────────────────────┐
                                    │   CloudWatch Alarm  │
                                    │   (Error Monitoring)│
                                    └──────────┬──────────┘
                                               │
                                               ▼
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  S3 Upload  │────▶│   Lambda    │────▶│  SNS Alert  │
│  (Trigger)  │     │ (Validator) │     │   (Email)   │
└─────────────┘     └──────┬──────┘     └─────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│                     S3 Data Lake                        │
├─────────────┬─────────────┬─────────────┬──────────────┤
│   Bronze    │   Silver    │    Gold     │   Quality    │
│   (Raw)     │  (Cleaned)  │ (Analytics) │  (Reports)   │
└──────┬──────┴──────┬──────┴──────┬──────┴──────────────┘
       │             │             │
       └─────────────┴─────────────┘
                     │
                     ▼
              ┌─────────────┐
              │   Athena    │
              │  (SQL/ETL)  │
              └─────────────┘
```

## Tech Stack

| Component | AWS Service | Purpose |
|-----------|-------------|---------|
| Data Lake Storage | S3 | Bronze/Silver/Gold layers |
| Serverless Compute | Lambda | Event-driven data validation |
| SQL Engine | Athena | Serverless queries & CTAS transformations |
| Metadata Catalog | Glue Data Catalog | Table schemas & partitions |
| Monitoring | CloudWatch | Lambda metrics & alarms |
| Alerting | SNS | Email notifications on failures |

## Data Lakehouse Layers

| Layer | Purpose | Location |
|-------|---------|----------|
| **Bronze** | Raw ingestion - untouched source data | `s3://bucket/bronze/raw/` |
| **Silver** | Cleaned & validated data | `s3://bucket/silver/clean/` |
| **Gold** | Analytics-ready, partitioned by month | `s3://bucket/gold/curated/` |
| **Quality** | Validation reports from Lambda | `s3://bucket/quality/reports/` |

## Project Structure

```
.
├── lambda/
│   └── validator.py          # Lambda function for data validation
├── athena/
│   ├── create_bronze_table.sql   # External table on raw data
│   ├── create_silver_ctas.sql    # ETL: Bronze → Silver (cleaning)
│   └── create_gold_ctas.sql      # ETL: Silver → Gold (analytics)
├── cloudwatch/
│   └── lambda_errors_alarm.json  # CloudWatch alarm definition
├── docs/
│   └── architecture.md           # Detailed architecture docs
├── README.md
└── .gitignore
```

## Setup Guide

### Prerequisites

- AWS Account with appropriate IAM permissions
- AWS CLI installed and configured
- S3 bucket created with the layer structure

### 1. Configure AWS CLI

```bash
aws configure
# Enter: Access Key, Secret Key, Region (us-east-2), Output (json)
```

### 2. Create S3 Bucket Structure

```bash
# Create bucket (replace YOUR-BUCKET-NAME)
aws s3 mb s3://YOUR-BUCKET-NAME --region us-east-2

# Create layer prefixes
aws s3api put-object --bucket YOUR-BUCKET-NAME --key bronze/raw/
aws s3api put-object --bucket YOUR-BUCKET-NAME --key silver/clean/
aws s3api put-object --bucket YOUR-BUCKET-NAME --key gold/curated/
aws s3api put-object --bucket YOUR-BUCKET-NAME --key quality/reports/
```

### 3. Upload Sample Data

Download [NYC Yellow Taxi data](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page) and upload:

```bash
aws s3 cp yellow_tripdata_2023-01.parquet s3://YOUR-BUCKET-NAME/bronze/raw/
```

### 4. Create Athena Tables

Run the SQL files in order in the Athena console:

1. `athena/create_bronze_table.sql` - Creates external table on raw data
2. `athena/create_silver_ctas.sql` - ETL to cleaned Silver layer
3. `athena/create_gold_ctas.sql` - ETL to partitioned Gold layer

### 5. Deploy Lambda Validator

1. Create Lambda function named `taxi-data-validator`
2. Copy code from `lambda/validator.py`
3. Configure S3 trigger:
   - Bucket: your bucket
   - Prefix: `bronze/raw/`
   - Suffix: `.parquet`
4. Add IAM permissions for S3 read/write and SNS publish

### 6. Set Up Monitoring

1. Create SNS topic: `taxi-validation-alerts`
2. Subscribe your email to the topic
3. Create CloudWatch alarm using `cloudwatch/lambda_errors_alarm.json`

## Data Quality Rules

The Silver layer applies these validation filters:

| Rule | Filter |
|------|--------|
| Passengers | `1 <= passenger_count <= 6` |
| Distance | `0 < trip_distance < 200 miles` |
| Fare | `0 <= fare_amount < $1000` |
| Time | `pickup_datetime < dropoff_datetime` |
| Vendor | `VendorID IN (1, 2)` |

## Sample Queries

### Trip Volume by Month
```sql
SELECT pickup_month, COUNT(*) as trips
FROM taxi_db.gold_trips
GROUP BY pickup_month;
```

### Revenue by Payment Type
```sql
SELECT payment_type_desc,
       SUM(total_amount) as revenue
FROM taxi_db.gold_trips
GROUP BY payment_type_desc
ORDER BY revenue DESC;
```

### Peak Hours Analysis
```sql
SELECT pickup_hour,
       COUNT(*) as trips,
       AVG(trip_duration_minutes) as avg_duration
FROM taxi_db.gold_trips
GROUP BY pickup_hour
ORDER BY trips DESC;
```

## Cost Optimization

This architecture leverages AWS Free Tier and serverless pricing:

- **S3**: Pay only for storage used
- **Athena**: $5/TB scanned (Parquet reduces this significantly)
- **Lambda**: 1M free requests/month
- **CloudWatch**: Basic monitoring free
- **SNS**: 1M publishes free

**Cost-saving features implemented:**
- Parquet format (columnar, compressed)
- Partitioning by month (reduces Athena scans)
- SNAPPY compression

## Security Considerations

- IAM roles with least-privilege access
- S3 bucket policies block public access
- No credentials stored in code
- Encryption at rest enabled on S3

## License

MIT
