# 02 EC2 and VPC basics

One web server in a public subnet. The inbound ports come from a variable.

## Network

```mermaid
flowchart LR
    internet(["Internet"]) --> igw["Internet gateway"]
    subgraph vpc["VPC 10.20.0.0/16"]
        subgraph subnet["Public subnet 10.20.0.0/24"]
            sg["Security group<br/>one rule per entry in ingress_rules"] --> web["EC2 instance<br/>Amazon Linux 2023, httpd"]
        end
    end
    igw --> sg
```

The subnet is public because its route table sends `0.0.0.0/0` to the internet gateway.

## Dependency graph

An arrow points from a resource to one that needs it.

```mermaid
flowchart TB
    ami[/"data.aws_ami.al2023"/] --> instance["aws_instance.web"]
    vpc["aws_vpc.this"] --> igw["aws_internet_gateway.this"]
    vpc --> subnet["aws_subnet.public"]
    vpc --> sg["aws_security_group.web"]
    igw --> rt["aws_route_table.public"]
    rt --> assoc["aws_route_table_association.public"]
    subnet --> assoc
    sg --> instance
    subnet --> instance
    assoc -.->|"depends_on"| instance
```

Solid arrows come from attribute references. The dashed arrow is declared, because the instance needs a working route when it boots but has no argument that refers to one.

## Inputs

| Variable | Default | Effect of changing it |
| --- | --- | --- |
| `ingress_rules` | none, required | Updates the security group in place |
| `instance_type` | `t3.micro` | Stops, resizes and starts the instance |
| `page_text` | `Hello from Terraform` | Replaces the instance, because the boot script runs only once |
| `vpc_cidr` | `10.20.0.0/16` | Replaces the VPC and almost everything in it |
| `name` | `tf-basics-web` | Replaces the security group, and renames the rest |
| `aws_region` | `us-east-1` | Moves everything to another Region |

## Usage

```bash
cd labs/00-terraform-basics/02-ec2-and-vpc-basics
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

## Verify

```bash
aws ec2 describe-instances --instance-ids "$(terraform output -raw instance_id)" \
  --query 'Reservations[].Instances[].[State.Name,ImageId,PublicIpAddress]' --output table
aws ec2 describe-security-groups --group-ids "$(terraform output -raw security_group_id)" \
  --query 'SecurityGroups[].IpPermissions[].[FromPort,IpRanges[0].CidrIp]' --output table
curl "$(terraform output -raw url)"
```

The page can take a minute or two to answer while the boot script installs the web server.

## Notes

- The image lookup takes the newest Amazon Linux 2023 release. When Amazon publishes one, the next plan replaces the instance. Pin the image ID where that isn't acceptable.
- Port 22 can't be opened to `0.0.0.0/0`. A validation rule rejects it at plan time.
- The security group owns its whole rule list. A rule added by hand is removed on the next apply.
- The page is served over plain HTTP. Port 443 is open, but no certificate is installed.
- Clean up with `make clean PART=02-ec2-and-vpc-basics` from the repository root.
