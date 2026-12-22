# Lab 01: Landing zone and Terraform state

## Problem

An enterprise runs more than 40 AWS accounts across four business units.

- Central security tooling must read every account.
- One deployment pipeline must release into every workload account.
- Neither may use static IAM credentials.
- Workload teams administer their own accounts, yet must not be able to stop audit logging, escalate past their permissions or work in unapproved regions.
- Terraform state must be shared, locked, encrypted and recoverable.

This lab builds the smallest organization that shows every one of those controls: a management account and three member accounts.

## Architecture

```text
+--------------------------- AWS Organization (root) ---------------------------+
|  SCP: baseline-guardrails (every member account, never the management account)|
|                                                                               |
|  +-- Management account ------------------------+                             |
|  | Organizations, SCPs, organization trail      |                             |
|  +-----+-------------------------------+--------+                             |
|        | (1) AssumeRole                | (7) CloudTrail events from           |
|        |     OrganizationAccount-      |     every account and region         |
|        |     AccessRole (bootstrap)    v                                      |
|  +-----|---- OU: Security -------------------------------------------------+  |
|  |     |     security account                                               |  |
|  |     |       role /platform/security-tooling --------------------+       |  |
|  |     |       S3 org-trail bucket (versioned, 365 days)           |       |  |
|  +-----|-----------------------------------------------------------|-------+  |
|        |                                                           |          |
|  +-----v---- OU: Infrastructure -------------------------------+   |          |
|  |           shared-services account                           |   |          |
|  |  (2) role /platform/pipeline                                |   |          |
|  |       |  (3) read, lock, write                              |   |          |
|  |       +------> S3 state bucket ---- KMS key                 |   |          |
|  |       |        labs/<lab>/terraform.tfstate + .tflock       |   |          |
|  +-------|-----------------------------------------------------+   |          |
|          |                                                         |          |
|          | (4) AssumeRole                         (5) AssumeRole   |          |
|          v                                                         v          |
|  +-- OU: Workloads / Prod --- SCP: region-restriction ---------------------+  |
|  |   payments-prod account                                                 |  |
|  |     role /platform/deploy (admin, capped    role /platform/audit        |  |
|  |       |  by workload-boundary)                (SecurityAudit)           |  |
|  |       v (6) CreateRole only if the new role carries workload-boundary   |  |
|  |     workload roles                                                      |  |
|  +-------------------------------------------------------------------------+  |
|                                                                               |
|  +-- OU: Workloads / NonProd (empty) --+  +-- OU: Suspended ---------------+  |
|  +-------------------------------------+  |  SCP: quarantine (deny all)    |  |
|                                           +--------------------------------+  |
+-------------------------------------------------------------------------------+
```

### Request paths

| Path | Request | Return |
| --- | --- | --- |
| Deploy | 2 -> 3 (take lock, read state) -> 4 -> 6 | API responses, then 3 (write state, release lock) |
| Audit | security-tooling -> 5 -> read-only API calls | Findings return to the security account |
| Logging | API call in any account -> 7 | None. Delivery is one way and members cannot change it |

A request in `payments-prod` succeeds only if all of these allow it, and none denies it:

```text
SCPs at root  ->  SCPs at Workloads  ->  SCPs at Prod  ->  SCPs at account
              ->  permissions boundary  ->  identity policy  ->  ALLOW
```

## Trade-offs

| Decision | Reason | Cost |
| --- | --- | --- |
| State bucket in `shared-services`, not the management account | SCPs never apply to the management account, so nothing there can be guarded by one | An extra role assumption on every run |
| Lock file in S3 instead of a DynamoDB table | The DynamoDB arguments of the S3 backend are deprecated. One store holds state and lock | Requires Terraform 1.11 or later |
| Customer managed KMS key for state, S3-managed encryption for the trail | State can hold secrets, so reading it takes a second, separate permission | One key to pay for and protect |
| Role trust uses the account principal plus `aws:PrincipalArn` | A role ARN used directly as a principal is stored as a unique ID and breaks if that role is recreated | The trusted account must also grant `sts:AssumeRole` |
| Deny-list SCPs on top of `FullAWSAccess` | Teams can adopt new services without a policy change | A new risky action is allowed until it is listed |
| Bootstrap role is exempt from two guardrails | The platform team needs a way back in | That role must be alarmed on and rarely used |

## First deployment

The state bucket does not exist yet, so the first run keeps state on disk and then moves it.

```bash
cp terraform.tfvars.example terraform.tfvars   # then edit it

# 1. Use local state until the bucket exists. Git ignores *_override.tf files.
cat > backend_override.tf <<'EOF'
terraform {
  backend "local" {}
}
EOF
terraform init

# 2. Create the accounts first. Three provider configurations need their IDs.
terraform apply -target=aws_organizations_account.this

# 3. Create everything else.
terraform apply

# 4. Move state into the new bucket.
terraform output -raw backend_config > env.s3.tfbackend
rm backend_override.tf
terraform init -migrate-state -backend-config=env.s3.tfbackend
```

## Tests

```bash
pytest -v tests/verify.py
```

The tests assume each role and attempt what it must not be able to do, such as stopping a trail, creating a user, creating a role without the boundary or calling an unapproved region.
