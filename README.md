# Overview

# Redpanda AWS BYOVPC Terraform Module

This Terraform module provisions the necessary AWS infrastructure for a Redpanda BYOVPC cluster. It configures IAM 
roles, security groups, VPC components, and storage resources required for deploying Redpanda in a customer's AWS 
environment.

## Module Overview

This module deploys several core components:

1. **IAM Configuration**: Creates IAM roles, policies, and instance profiles for various Redpanda components
2. **Network Infrastructure**: Provisions VPC, subnets, route tables, and NAT gateways
3. **Security Groups**: Sets up security groups with appropriate ingress/egress rules
4. **Storage Resources**: Creates S3 buckets for cloud storage and management, and DynamoDB table for state locking

## Guidance

1. Either `private_subnet_ids` or `private_subnet_cidrs` must be provided.
2. For Private Link support, set `enable_private_link = true`.
3. The tags specified in `condition_tags` must also be provided during cluster creation. The agent can only modify the IAM policies, and modify, delete or tag the IAM roles, that carry all of these tags. If several clusters share an AWS account, keep each agent to its own cluster's IAM by giving every cluster the same tag key with a different value, for example `redpanda-deployment = "<unique name>"`, here and on the cluster when it is created. Tag sets that only differ are not enough: if every tag of one cluster is also on another (for example one keeps only the default `redpanda-managed = "true"` and the other adds a tag to it), the first cluster's agent can still modify the second cluster's IAM. Do not add, remove or change these tags after the cluster is created: the agent cannot re-tag the IAM resources it has already created, so it could no longer update or delete them, and deleting the cluster would hang.
4. The module includes proper tag handling for all resources using `default_tags`.
5. For read replica clusters, configure `source_cluster_bucket_names` and `reader_cluster_id`.
6. It can be useful to add ignore_tags to your workspace AWS provider declaration to avoid Terraform attempting to remove tags applied by external automation. More information is available here: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/resource-tagging#ignoring-changes-in-all-resources. Do not let `ignore_tags` match the `redpanda-byovpc-module-owned` tag (for example with `key_prefixes = ["redpanda-"]`), and allow that tag in any AWS Organizations tag policy. The module puts it on every IAM role and policy it creates, and it is what stops another cluster's agent in the same account from modifying them.
7. To enable Redpanda SQL, set `enable_redpanda_sql = true`. The module creates the cloud-storage S3 bucket (server-side encryption AES256, versioning Disabled, public access blocked by a managed `aws_s3_bucket_public_access_block`) along with a dedicated node-group IAM instance profile and security group. Wire the module outputs `rpsql_node_group_instance_profile_arn`, `rpsql_security_group_arn`, and `rpsql_cloud_storage_bucket_arn` into the Redpanda cluster's customer-managed resources (`rpsql_node_group_instance_profile`, `rpsql_security_group`, and `rpsql_cloud_storage_bucket`). If an SCP denies `s3:PutBucketPublicAccessBlock`, set `create_rpsql_public_access_block = false`; on an existing deployment, follow its description first.
8. Keep `create_eks_nodegroup_service_linked_role = true` (the default) unless you manage the EKS node group service-linked role yourself. See [EKS Node Group Service-Linked Role](#eks-node-group-service-linked-role) for details.
9. For a dual (public+private) listener cluster, set `enable_public_private_connections = true` and provide public subnets in every AZ that has a private subnet. See [Dual (public+private) listener clusters](#dual-publicprivate-listener-clusters) for details.
10. For Redpanda Connect egress connections (pipelines reaching services over AWS PrivateLink), set `egress_endpoint_subnet_cidrs` (when this module creates the VPC) or `egress_endpoint_subnet_ids` (existing subnets dedicated to the endpoints, not among `private_subnet_ids` or `public_subnet_ids`), one subnet per availability zone the cluster uses. The module then creates the endpoint security group, which admits TCP from the Redpanda Connect nodes, and lets the Redpanda Connect role manage VPC endpoints in those subnets only. Set the outputs `egress_endpoint_subnet_arns` and `egress_endpoint_security_group_arn` as the network's customer-managed `egress_endpoint_subnets` and `egress_endpoint_security_group`. Each endpoint is tagged with the cluster's cloud provider tags, so every `condition_tags` entry must be among them; a `condition_tags` key containing `:` can't be used, because those keys are dropped from endpoint tags.

## EKS Node Group Service-Linked Role

EKS managed node groups require the `AWSServiceRoleForAmazonEKSNodegroup` service-linked role to exist in the AWS
account. This role is normally created automatically the first time an EKS node group is created in an account, but in
brand new (or tightly restricted) AWS accounts it may not exist yet. If it is missing, Redpanda cluster creation fails
when provisioning the EKS node groups with an IAM error such as:

```
Error creating node group: operation error EKS: CreateNodegroup ... GetRole ...
role AWSServiceRoleForAmazonEKSNodegroup ... cannot be found
```

To avoid this, the module ensures the role exists by running
`aws iam create-service-linked-role --aws-service-name eks-nodegroup.amazonaws.com` when
`create_eks_nodegroup_service_linked_role = true` (the default). This requires:

- The AWS CLI to be installed and on the `PATH` of the machine running `terraform apply` (the role is created via a
  `local-exec` provisioner).
- The credentials used by the AWS CLI to have the `iam:CreateServiceLinkedRole` permission.

If the role already exists in the account, the command is a no-op and the apply continues.

Set `create_eks_nodegroup_service_linked_role = false` only if you manage this role separately or cannot run the AWS
CLI from your Terraform environment. In that case, create the role manually before creating the Redpanda cluster:

```shell
aws iam create-service-linked-role --aws-service-name eks-nodegroup.amazonaws.com
```

## Examples

### Basic Usage where module will create the VPC

```terraform
module "redpanda_byoc" {
  source = "redpanda-data/redpanda-byovpc/aws"

  region = "us-east-2"
  zones  = [
    "use2-az1",
    "use2-az2",
    "use2-az3"
  ]

  common_prefix = "redpanda-prod"

  vpc_cidr_block       = "10.0.0.0/16"
  private_subnet_cidrs = [
    "10.0.0.0/24",
    "10.0.2.0/24",
    "10.0.4.0/24",
    "10.0.6.0/24",
    "10.0.8.0/24",
    "10.0.10.0/24"
  ]
  public_subnet_cidrs = [
    "10.0.1.0/24",
    "10.0.3.0/24",
    "10.0.5.0/24",
    "10.0.7.0/24",
    "10.0.9.0/24",
    "10.0.11.0/24"
  ]

  default_tags = {
    "Environment" = "production"
    "Project"     = "redpanda"
    "Terraform"   = "true"
  }
}
```

### Using Existing VPC and Subnets

```terraform
module "redpanda_byoc" {
  source = "redpanda-data/redpanda-byovpc/aws"

  region = "us-east-2"
  zones  = [
    "use2-az1",
    "use2-az2",
    "use2-az3"
  ]

  common_prefix = "redpanda-dev"

  vpc_id             = "vpc-1234567890abcdef0"
  private_subnet_ids = ["subnet-1234567890abcdef0", "subnet-0fedcba0987654321"]

  default_tags = {
    "Environment" = "development"
    "Project"     = "redpanda"
    "Terraform"   = "true"
  }
}
```

### With Private Link Enabled

```terraform
module "redpanda_byoc" {
  source = "redpanda-data/redpanda-byovpc/aws"

  region = "us-east-2"
  zones  = [
    "use2-az1",
    "use2-az2",
    "use2-az3"
  ]

  common_prefix = "redpanda-staging"

  vpc_cidr_block       = "10.0.0.0/16"
  private_subnet_cidrs = [
    "10.0.0.0/24",
    "10.0.2.0/24",
    "10.0.4.0/24"
  ]

  enable_private_link = true

  default_tags = {
    "Environment" = "staging"
    "Project"     = "redpanda"
    "Terraform"   = "true"
  }
}
```

`enable_private_link = true` also allows the Elastic Load Balancing v2 actions in the **agent
permissions boundary** that the Private Link controller needs. The controller is an agent-created
IRSA role capped by that boundary and manages the per-broker listeners and target groups on the
cluster's network load balancer. An existing Private Link deployment must re-apply this module
(and then re-run `rpk cloud byoc aws apply`) before Redpanda moves the cluster onto the controller;
without it the controller's calls are denied with
`... because no permissions boundary allows the elasticloadbalancing:CreateListener action`.


## Dual (public+private) listener clusters

To host a **dual listener** cluster — one that serves both a public, internet-reachable Kafka API
tier and a private tier from the same brokers — set `enable_public_private_connections = true` and provide
public subnets in **every AZ that has a private (broker) subnet**, either as existing subnets via
`public_subnet_ids` or as CIDRs for the module to create via `public_subnet_cidrs`. Set only one of
the two; providing both fails the apply.

`public_subnet_cidrs` only applies when **this module creates the VPC**. If you bring your own VPC
via `vpc_id` — the BYOVPC case — the module does not create subnets, so supply existing ones via
`public_subnet_ids`; setting `public_subnet_cidrs` alongside `vpc_id` fails with a precondition.

Enabling this opens the Redpanda node security group's public-tier broker ports (`30042-30044`) to
`0.0.0.0/0`; the private tier's ports (`30092-30094`) and the Admin API stay restricted to private
ranges and are reached only through the internal seed load balancer.

If you provide existing public subnets via `public_subnet_ids`, each one must:

1. Have a route to an internet gateway.
2. Be tagged `"kubernetes.io/role/elb" = 1`.
3. Have `map_public_ip_on_launch` enabled — brokers there advertise per-broker node addresses, so
   without it the public tier advertises addresses that do not resolve. This one **is** validated.

Requirements 1 and 2 are **not** validated by the module: the cluster fails later rather than at
plan. Module-created subnets satisfy all three.

If any AZ with a private subnet has no corresponding public subnet, the **apply** fails with a
precondition error naming the missing AZ (mid-apply, not at plan, when the module is creating the
subnets: the check reads `data.aws_subnet.public`, whose values are unknown until they exist) (it does not silently degrade or place brokers in the
wrong AZ). Fix it by adding a public subnet — via `public_subnet_ids` or `public_subnet_cidrs` — in
that AZ.

The module exports `public_subnet_id_list` (subnet IDs) and `public_subnet_arns` (subnet ARNs) for
wiring into the Redpanda cluster's customer-managed resources.

This module only opens the ports and validates/exports the subnets; it is a prerequisite, not the
whole feature. A dual BYOVPC cluster also needs a corresponding change on the control-plane side
(per-AZ seed-subnet selection) before it can actually be created.

```terraform
module "redpanda_byoc" {
  source = "redpanda-data/redpanda-byovpc/aws"

  region = "us-east-2"
  zones  = [
    "use2-az1",
    "use2-az2",
    "use2-az3"
  ]

  common_prefix = "redpanda-dual"

  vpc_cidr_block       = "10.0.0.0/16"
  private_subnet_cidrs = [
    "10.0.0.0/24",
    "10.0.2.0/24",
    "10.0.4.0/24"
  ]
  public_subnet_cidrs = [
    "10.0.1.0/24",
    "10.0.3.0/24",
    "10.0.5.0/24"
  ]

  enable_public_private_connections = true

  default_tags = {
    "Environment" = "production"
    "Project"     = "redpanda"
    "Terraform"   = "true"
  }
}
```

## AWS Glue Iceberg catalog

To use AWS Glue Data Catalog as the Iceberg REST catalog
(`iceberg_catalog_type=rest` with endpoint
`https://glue.<region>.amazonaws.com/iceberg`, `aws_sigv4` authentication and
`iceberg_rest_catalog_credentials_source=sts`), set
`enable_glue_iceberg_catalog = true`. The module then:

1. Allows the required Glue catalog/database/table actions in the **agent
   permissions boundary**, scoped to this account and region — without this,
   the boundary caps every agent-created role and no attached policy can grant
   Glue access (denials read
   `... because no permissions boundary allows the glue:GetCatalog action`).
2. Creates a read/write `glue-iceberg` IAM policy with the same scoping,
   exported as `glue_iceberg_policy_arn`, for the brokers.
3. With `enable_redpanda_sql = true`, creates a read-only `glue-iceberg-ro`
   IAM policy, exported as `glue_iceberg_read_only_policy_arn`, for the
   Redpanda SQL engine. It allows only the Glue `Get*` calls on the catalog
   and on the databases in `glue_iceberg_namespaces` (default `["redpanda"]`).
   Set that variable to the cluster's `iceberg_default_catalog_namespace` if
   you changed it.
4. With `enable_redpanda_sql = true`, also creates a read/write
   `glue-iceberg-rpsql` IAM policy, exported as
   `glue_iceberg_rpsql_policy_arn`, for Redpanda SQL Iceberg writes. Like the
   broker policy, it covers every Glue database in this account and region,
   and it can also update and delete databases.

The only Glue callers are two **agent-created IRSA roles** — Glue (like S3)
never goes through the node group instance profiles. Both roles exist only
after cluster creation, so the module cannot attach the policies to them
itself. Attach them from the workspace that creates the `redpanda_cluster`
(the role names are deterministic):

```terraform
resource "aws_iam_role_policy_attachment" "glue_broker_irsa" {
  role       = "redpanda-cloud-storage-manager-${redpanda_cluster.this.id}"
  policy_arn = module.redpanda_byovpc.glue_iceberg_policy_arn
  depends_on = [redpanda_cluster.this]
}

resource "aws_iam_role_policy_attachment" "glue_rpsql_engine_irsa" {
  role       = "redpanda-${redpanda_cluster.this.id}-redpanda-oxla-cluster"
  policy_arn = module.redpanda_byovpc.glue_iceberg_read_only_policy_arn
  depends_on = [redpanda_cluster.this]

  lifecycle {
    create_before_destroy = true
  }
}
```

Without these, Iceberg translation fails its first catalog call
(`glue:GetCatalog`) and writes nothing — no data files, no DLQ — and the
Redpanda SQL engine's `REFRESH` of the Glue-backed catalog fails with
`Forbidden`.

If you attached `glue_iceberg_policy_arn` to the Redpanda SQL role before,
switch that attachment to `glue_iceberg_read_only_policy_arn`. Until you do,
the Redpanda SQL engine keeps write access to every Glue database in the
account and region. Changing `policy_arn` replaces the attachment;
`create_before_destroy` attaches the new policy before the old one is
detached, so queries keep working.

For Redpanda SQL Iceberg writes, attach `glue_iceberg_rpsql_policy_arn` to
the Redpanda SQL role instead of `glue_iceberg_read_only_policy_arn` (change
`policy_arn` in the attachment above). Keep the read-only policy if Redpanda
SQL only reads Iceberg tables. S3 writes by Redpanda SQL need no extra
policy: Redpanda limits them to the `rpsql_<cluster id>/` prefix of the cloud
storage bucket (`cloud_storage_bucket_arn`).

## Development

CI (`.github/workflows/terraform.yml`) runs `terraform fmt -check -recursive -diff`, `tflint --recursive` (configured in `.tflint.hcl`), `terraform validate`, `tests/iam_guard.sh` and `terraform test -filter=tests/egress_endpoints.tftest.hcl` on every pull request and on pushes to `main`. `tests/iam_guard.sh` renders the module with a mocked AWS provider (no credentials needed; requires Terraform 1.7 or later and `python3`) and fails if the agent's policies would let it modify its own role or policies, any other IAM role or policy this module creates, or another deployment's. It also checks that each `RedpandaAgentDeny*` statement is still needed and that the check fails on the module from before those statements existed.

If you add an IAM role or policy, or attach a new policy to the agent role, add an override for it in `tests/iam_guard.tftest.hcl`; the check fails and names the resource until you do.

`tests/egress_endpoints.tftest.hcl` checks the egress endpoint subnets, their guards, the security group and the permission boundary statements.
