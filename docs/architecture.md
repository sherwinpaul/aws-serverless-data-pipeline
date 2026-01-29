# Architecture Deep Dive

## System Design

This pipeline implements the **Medallion Architecture** (Bronze-Silver-Gold), a proven pattern used by companies like Databricks, Netflix, and Uber for building reliable data lakehouses.

## Data Flow

```
[Data Source] → [Bronze] → [Silver] → [Gold] → [Analytics/BI]
     ↓              ↓
[S3 Trigger]   [Quality Reports]
     ↓
[Lambda Validator]
     ↓
[CloudWatch] → [SNS Alert]
```

## Component Details

### S3 Data Lake

The S3 bucket serves as our data lake with clear separation of concerns:

```
s3://bucket/
├── bronze/raw/           # Landing zone for raw data
├── silver/clean/         # Validated, deduplicated data
├── gold/curated/         # Analytics-optimized, partitioned
└── quality/reports/      # Validation results (JSON)
```

**Why S3?**
- Infinite scalability
- 11 9's durability
- Cost-effective storage tiers
- Native integration with Athena

### Lambda Validator

Event-driven serverless function that:
1. Triggers on S3 `PUT` events
2. Validates file format and accessibility
3. Generates quality reports
4. Alerts on failures via SNS

**Trigger Configuration:**
- Event: `s3:ObjectCreated:*`
- Prefix: `bronze/raw/`
- Suffix: `.parquet`

### Athena ETL

Uses CTAS (Create Table As Select) for serverless transformations:

```
Bronze (External Table)
    ↓ CTAS with filters
Silver (Managed Table)
    ↓ CTAS with partitioning
Gold (Managed Table, Partitioned)
```

**Benefits of CTAS:**
- No cluster management
- Pay per query
- Automatic Parquet conversion
- Built-in compression

### Monitoring Stack

```
Lambda Execution
    ↓
CloudWatch Metrics (Errors, Duration, Invocations)
    ↓
CloudWatch Alarm (Errors >= 1)
    ↓
SNS Topic
    ↓
Email Notification
```

## Design Decisions

### Why Parquet?

| Feature | Benefit |
|---------|---------|
| Columnar | Read only needed columns |
| Compressed | 75% smaller than CSV |
| Schema | Self-describing |
| Predicate pushdown | Filter at storage layer |

### Why Partition by Month?

- Queries often filter by date range
- Athena scans only relevant partitions
- Significant cost reduction (up to 90%)

### Why Serverless?

| Traditional | Serverless |
|-------------|------------|
| Always-on clusters | Pay per use |
| Capacity planning | Auto-scaling |
| Maintenance overhead | Fully managed |

## Scaling Considerations

### Current Design (Small-Medium)
- Single Lambda for validation
- Sequential CTAS jobs
- Monthly partitions

### Production Enhancements
- Step Functions for orchestration
- Daily/hourly partitions
- Multiple Lambdas for parallel validation
- Glue Jobs for heavy transformations
- Lake Formation for governance

## Security Model

```
┌─────────────────────────────────────────┐
│              IAM Boundary               │
├─────────────────────────────────────────┤
│  Lambda Role                            │
│  ├── s3:GetObject (bronze/*)           │
│  ├── s3:PutObject (quality/*)          │
│  └── sns:Publish (alerts topic)         │
├─────────────────────────────────────────┤
│  Athena Role                            │
│  ├── s3:* (data lake bucket)           │
│  ├── glue:* (data catalog)             │
│  └── athena:* (query execution)         │
└─────────────────────────────────────────┘
```

## Cost Model

| Service | Pricing | Optimization |
|---------|---------|--------------|
| S3 | $0.023/GB/month | Lifecycle policies |
| Athena | $5/TB scanned | Partitioning, Parquet |
| Lambda | $0.20/1M requests | Efficient code |
| CloudWatch | $0.30/alarm | Consolidated alarms |
| SNS | $0.50/1M publishes | Batch notifications |

**Estimated monthly cost for this demo: < $1**
