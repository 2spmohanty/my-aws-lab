# 04 Two-VPC peering

Two private networks joined by a VPC peering connection, with a server in each that accepts traffic only from the other. Each VPC and everything inside it comes from one entry in a map.

## Network

```mermaid
flowchart LR
    subgraph alpha["VPC alpha: 10.10.0.0/16"]
        sa["Server<br/>10.10.1.0/24"] --- ra["Route table<br/>10.20.0.0/16 to peering"]
    end
    subgraph beta["VPC beta: 10.20.0.0/16"]
        rb["Route table<br/>10.10.0.0/16 to peering"] --- sb["Server<br/>10.20.1.0/24"]
    end
    ra --- pcx(["Peering<br/>connection"])
    pcx --- rb
```

## What a connection needs

| Piece | Why |
| --- | --- |
| An active peering connection | Creates the path between the two VPCs |
| A route in **both** VPCs | A request needs a way there, and the reply needs a way back |
| An ingress rule on the receiver | Accepts the service port from the other server's security group |
| An egress rule on the sender | Allows the request out. Replies are allowed automatically |

## Inputs

| Variable | Default | Effect of changing it |
| --- | --- | --- |
| `vpcs` | none, required | A new range replaces that VPC and everything in it. The keys must be `alpha` and `beta` |
| `service_port` | `8080` | Updates the four rules in place and replaces both servers |
| `name` | `tf-basics-peering` | Replaces the security groups and their rules, and updates tags on the rest |
| `aws_region` | `us-east-1` | Moves everything to another Region |

## Usage

```bash
cd labs/00-aws-devops/04-two-vpc-peering
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

## Verify

```bash
aws ec2 describe-vpc-peering-connections \
  --vpc-peering-connection-ids "$(terraform output -raw peering_connection_id)" \
  --query 'VpcPeeringConnections[0].Status.Code' --output text
aws ec2 describe-route-tables \
  --filters Name=tag:Project,Values=tf-basics-peering \
  --query 'RouteTables[].Routes[?VpcPeeringConnectionId][].[DestinationCidrBlock,State]' --output text
```

The connection should be `active`, with one active route to each range.

## Notes

- Peered VPCs must not have overlapping IPv4 ranges.
- Peering is not transitive. If alpha peers with beta and beta peers with a third VPC, alpha still can't reach the third. Many VPCs are better served by a transit gateway.
- `auto_accept` works because both VPCs are in the same account and Region.
- The servers have no internet access, public address or SSH.
- Clean up with `make clean PART=04-two-vpc-peering` from the repository root.
