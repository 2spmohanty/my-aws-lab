# my-aws-lab

AWS landing zone, networking and distributed systems patterns, written in Terraform. Each lab solves one enterprise problem and proves the result with behavioural tests.

## Labs

| Lab | Problem it solves | Status |
| --- | --- | --- |
| [00 Terraform basics](labs/00-terraform-basics/) | Learn how Terraform plans, orders and records changes, in four small root modules | In progress |
| [01 Landing zone and state](labs/01-landing-zone-and-state/) | Give security and deployment tooling cross-account access without static credentials, inside guardrails that workload teams cannot remove | In progress |
| 02 VPC internals and security | Dual-stack routing, NACLs, security groups and VPC endpoints | Planned |
| 03 Event-driven distributed systems | EventBridge, SQS FIFO and dead-letter queues, idempotency, Kinesis | Planned |
| 04 Global resilience and DR | DynamoDB global tables, S3 replication, regional failover | Planned |
| 05 Production Terraform and policy as code | Modules, `moved`, `import` and `removed` blocks, policy checks | Planned |
| 06 Transit Gateway hub and spoke with BGP | Segmented routing, Site-to-Site VPN, BGP path control | Planned |
| 07 Zero-trust inspection VPC | CloudFront OAC, WAFv2, Gateway Load Balancer, Network Firewall | Planned |
| 08 Hybrid DNS, PrivateLink and Lattice | Route 53 Resolver, RAM sharing, service connectivity choices | Planned |
| 09 EKS networking at scale | VPC CNI custom networking and prefix delegation | Planned |

## Design principles

- **One state per lab.** A bad apply or a lost lock affects one lab, not the whole estate.
- **No static credentials.** People and pipelines assume roles. Access keys are denied by policy in member accounts.
- **Guardrails sit above the account.** Service control policies hold even against an account administrator.
- **Tests attempt the forbidden action.** A guardrail counts as working only when a real request is refused.
- **Plans are reviewed, then applied unchanged.** `make plan` writes the file that `make apply` runs.
- **Tool versions are pinned.** Terraform and its providers use exact versions. `.terraform.lock.hcl` and `uv.lock` record the checksums.

## Layout

```text
my-aws-lab/
├── Makefile       # init, fmt, validate, plan, apply, destroy, test
├── modules/       # Shared internal modules, from Lab 05
└── labs/
    └── NN-name/   # One root module with its own state
```

## Usage

Requires Terraform 1.17.2, AWS CLI v2 and [uv](https://docs.astral.sh/uv/). `uv sync` installs the locked Python dependencies into `.venv`.

```bash
uv sync --locked
make help
make init     LAB=01-landing-zone-and-state
make validate LAB=01-landing-zone-and-state
make plan     LAB=01-landing-zone-and-state
make apply    LAB=01-landing-zone-and-state
make test     LAB=01-landing-zone-and-state
```

Lab 01 creates the bucket that stores state for every lab, so its first run follows the bootstrap steps in its own README.
