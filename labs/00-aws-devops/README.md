# 00 AWS DevOps

Four small root modules, each with its own state, that cover the Terraform needed for the larger labs.

| Part | Builds | Terraform concepts | Status |
| --- | --- | --- | --- |
| [01 S3 and state](01-s3-and-state/) | Versioned bucket with a lifecycle rule | Blocks, variables, locals, outputs, state, in-place update and replacement | Done |
| [02 EC2 and VPC basics](02-ec2-and-vpc-basics/) | VPC, public subnet, security group, instance | Dependency graph, data sources, dynamic blocks | Done |
| [03 Simple event-driven](03-simple-event-driven/) | S3 notifications, SQS, Lambda | `for_each`, `count`, `jsonencode`, packaging, ARN wiring | Done |
| [04 Two-VPC peering](04-two-vpc-peering/) | Two peered VPCs with routes and security groups | `for_each` over maps, references by key | In progress |

## Clean up

Run from the repository root:

```bash
make clean PART=01-s3-and-state
```

[clean.py](clean.py) lists the resources in that part's state and asks for confirmation. It then deletes every object version in the part's buckets, runs `terraform destroy`, and removes the empty state files. Resources that belong to other states are never touched.
