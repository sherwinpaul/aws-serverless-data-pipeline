"""
AWS Lambda function for validating taxi trip data uploads.
Triggered by S3 events when new Parquet files land in the Bronze layer.
"""

import json
import boto3
from datetime import datetime

s3 = boto3.client("s3")
sns = boto3.client("sns")

# Configure your SNS topic ARN for failure alerts
SNS_TOPIC_ARN = "arn:aws:sns:us-east-2:YOUR_ACCOUNT_ID:taxi-validation-alerts"


def validate_file(bucket: str, key: str) -> dict:
    """
    Perform validation checks on the uploaded file.
    Returns a validation report dictionary.
    """
    validation_report = {
        "file": key,
        "bucket": bucket,
        "timestamp": datetime.utcnow().isoformat(),
        "checks": []
    }

    try:
        # Check 1: File exists and is accessible
        response = s3.head_object(Bucket=bucket, Key=key)
        file_size = response["ContentLength"]

        validation_report["checks"].append({
            "check": "file_accessible",
            "status": "PASSED",
            "details": f"File size: {file_size} bytes"
        })

        # Check 2: File size validation (not empty, not suspiciously small)
        if file_size < 1000:
            validation_report["checks"].append({
                "check": "file_size",
                "status": "WARNING",
                "details": f"File size ({file_size} bytes) is unusually small"
            })
        else:
            validation_report["checks"].append({
                "check": "file_size",
                "status": "PASSED",
                "details": f"File size ({file_size} bytes) is within expected range"
            })

        # Check 3: File format validation
        if key.endswith(".parquet"):
            validation_report["checks"].append({
                "check": "file_format",
                "status": "PASSED",
                "details": "File is in Parquet format"
            })
        else:
            validation_report["checks"].append({
                "check": "file_format",
                "status": "FAILED",
                "details": f"Expected .parquet file, got: {key.split('.')[-1]}"
            })

        # Determine overall status
        statuses = [check["status"] for check in validation_report["checks"]]
        if "FAILED" in statuses:
            validation_report["status"] = "FAILED"
        elif "WARNING" in statuses:
            validation_report["status"] = "WARNING"
        else:
            validation_report["status"] = "PASSED"

    except Exception as e:
        validation_report["status"] = "FAILED"
        validation_report["checks"].append({
            "check": "file_accessible",
            "status": "FAILED",
            "details": str(e)
        })

    return validation_report


def lambda_handler(event, context):
    """
    Main Lambda handler triggered by S3 upload events.
    Validates files and writes reports to the quality layer.
    """
    try:
        # Extract S3 event details
        record = event["Records"][0]
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]

        print(f"Processing file: s3://{bucket}/{key}")

        # Run validation
        report = validate_file(bucket, key)

        # Generate report key
        report_key = key.replace("bronze/raw/", "quality/reports/") + "_report.json"

        # Write validation report to S3
        s3.put_object(
            Bucket=bucket,
            Key=report_key,
            Body=json.dumps(report, indent=2),
            ContentType="application/json"
        )

        print(f"Validation report written to: s3://{bucket}/{report_key}")

        # Send SNS alert if validation failed
        if report["status"] == "FAILED":
            try:
                sns.publish(
                    TopicArn=SNS_TOPIC_ARN,
                    Subject="Taxi Data Validation Failed",
                    Message=json.dumps(report, indent=2)
                )
                print("Failure alert sent via SNS")
            except Exception as sns_error:
                print(f"Warning: Could not send SNS alert: {sns_error}")

        return {
            "statusCode": 200,
            "body": json.dumps({
                "status": "success",
                "validation_result": report["status"],
                "report_location": f"s3://{bucket}/{report_key}"
            })
        }

    except Exception as e:
        print(f"Error processing event: {e}")
        raise e
