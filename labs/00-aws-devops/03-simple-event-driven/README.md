# 03 Simple event-driven

A file uploaded to S3 becomes a message in a queue, and a Lambda function processes it. Each entry in one variable adds a complete route.

## Event flow

```mermaid
flowchart LR
    file(["Upload"]) --> bucket["S3 bucket"]
    bucket -->|"images/"| q1["SQS queue<br/>images"]
    bucket -->|"documents/"| q2["SQS queue<br/>documents"]
    q1 --> fn["Lambda function"]
    q2 --> fn
    fn --> logs["CloudWatch Logs"]
    q1 -.->|"3 failures"| dlq["Dead-letter queue"]
    q2 -.->|"3 failures"| dlq
```

The queue between S3 and Lambda holds messages while the function is slow or failing, so a short outage delays an upload instead of losing it.

## Permissions

Three separate policies make the flow work.

| Policy | Attached to | Allows |
| --- | --- | --- |
| Queue policy | Each queue | S3 to send messages, only from this bucket and account |
| Trust policy | The function's role | The Lambda service to assume the role |
| Role policy | The function's role | Reading these queues and writing to this log group |

## Inputs

| Variable | Default | Effect of changing it |
| --- | --- | --- |
| `queues` | none, required | Adds or removes a queue, its policies and its trigger. Renaming a key replaces them |
| `name_suffix` | none, required | Replaces the bucket |
| `enable_dead_letter_queue` | `true` | Adds or removes the dead-letter queue and the rules that fill it |
| `name` | `tf-basics-events` | Replaces everything |
| `aws_region` | `us-east-1` | Moves everything to another Region |

## Usage

```bash
cd labs/00-aws-devops/03-simple-event-driven
cp terraform.tfvars.example terraform.tfvars   # then choose a name_suffix
terraform init
terraform plan
terraform apply
```

SQS attribute changes take time to settle, so the first apply can run for one to two minutes.

## Verify

```bash
BUCKET=$(terraform output -raw bucket_name)
echo "hello" | aws s3 cp - "s3://$BUCKET/images/hello.txt"
sleep 15
aws logs filter-log-events --log-group-name "$(terraform output -raw log_group_name)" \
  --filter-pattern '"queue"' --query 'events[].[message]' --output text
```

An empty file makes the function fail on purpose. After three attempts, its message moves to the dead-letter queue.

## Notes

- Prefixes must not overlap. S3 rejects two notifications that match the same key and event.
- A message can arrive more than once, so a real function must be safe to run twice on the same file.
- The visibility timeout is six times the function timeout, which leaves room for retries when the function is throttled.
- Clean up with `make clean PART=03-simple-event-driven` from the repository root.
