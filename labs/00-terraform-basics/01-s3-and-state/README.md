# 01 S3 and state

A versioned S3 bucket that deletes old object versions after 30 days. State is stored on local disk.

## Resources

```mermaid
flowchart TB
    vars["variables.tf + terraform.tfvars"] --> locals["locals<br/>bucket_name, common_tags"]
    locals --> bucket["aws_s3_bucket.this"]
    bucket -->|"id"| versioning["aws_s3_bucket_versioning.this"]
    bucket -->|"id"| lifecycle["aws_s3_bucket_lifecycle_configuration.this"]
    versioning -.->|"depends_on"| lifecycle
```

Solid arrows are attribute references, which Terraform turns into ordering by itself. The dashed arrow is declared with `depends_on`, because no attribute expresses it.

## How a change reaches AWS

```mermaid
flowchart TB
    config["Configuration<br/>*.tf files"] --> plan{"terraform plan"}
    state["State<br/>terraform.tfstate"] --> plan
    aws["AWS<br/>read during refresh"] --> plan
    plan -->|"~ in place, -/+ replace"| apply["terraform apply"]
    apply -->|"1. calls the API"| result["Updated resources in AWS"]
    apply -->|"2. records the result"| newstate["Updated terraform.tfstate"]
```

## Inputs

| Variable | Default | Effect of changing it |
| --- | --- | --- |
| `name_suffix` | none, required | Replaces the bucket, because S3 cannot rename one |
| `environment` | `dev` | Replaces the bucket, because it is part of the name |
| `aws_region` | `us-east-1` | Replaces the bucket |
| `owner` | `platform` | Updates a tag in place |
| `noncurrent_retention_days` | `30` | Updates the lifecycle rule in place |

## Usage

```bash
cd labs/00-terraform-basics/01-s3-and-state
cp terraform.tfvars.example terraform.tfvars   # then choose a name_suffix
terraform init
terraform plan
terraform apply
```

## Verify

```bash
BUCKET=$(terraform output -raw bucket_name)
aws s3api head-bucket --bucket "$BUCKET"
aws s3api get-bucket-versioning --bucket "$BUCKET"
aws s3api get-bucket-lifecycle-configuration --bucket "$BUCKET"
aws s3api get-bucket-tagging --bucket "$BUCKET"
```

## Notes

- S3 blocks public access and encrypts objects by default on new buckets, so this module declares neither.
- Deleting old versions is permanent. Choose a retention period that outlasts the time it takes to notice a bad overwrite.
- Clean up with `make clean PART=01-s3-and-state` from the repository root.
