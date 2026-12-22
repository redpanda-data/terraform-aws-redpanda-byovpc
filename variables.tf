variable "region" {
  type        = string
  description = <<-HELP
  The region where the VPC lives. Required.
  HELP
}

variable "aws_account_id" {
  type        = string
  default     = ""
  description = <<-HELP
  The AWS account ID where the Redpanda cluster will live. If not set, the
  account ID of the underlying Terraform run STS identity will be used.
  HELP
}

variable "public_subnet_cidrs" {
  type        = list(string)
  default     = []
  description = <<-HELP
  One public subnet will be created per cidr in this list.
  HELP
}

variable "private_subnet_cidrs" {
  type = list(string)
  default = [
    "10.0.0.0/24",
    "10.0.2.0/24",
    "10.0.4.0/24",
    "10.0.6.0/24",
    "10.0.8.0/24",
    "10.0.10.0/24"
  ]
  description = <<-HELP
  One private subnet will be created per cidr in this list.
  HELP
}

variable "private_subnet_ids" {
  type        = list(string)
  default     = []
  description = <<-HELP
  List of private subnet ids if created externally to this terraform. One of private_subnet_cidrs or private_subnet_ids
  must be provided.
  HELP
}

variable "public_subnet_ids" {
  type        = list(string)
  default     = []
  description = <<-HELP
  List of existing public subnet ids, for a VPC created outside this module. Required for a dual
  listener cluster, which places broker nodes and the internet-facing seed load balancer in public
  subnets. Each subnet must have a route to an internet gateway and be tagged
  "kubernetes.io/role/elb" = 1. Mutually exclusive with public_subnet_cidrs.
  HELP
}

variable "zones" {
  type = list(string)
  default = [
    "use2-az1",
    "use2-az2",
    "use2-az3"
  ]
  description = <<-HELP
  The Availability Zone IDs to assign to the subnets, will be round-robined for each public and private subnet cidr.
  HELP
}

variable "condition_tags" {
  type = map(string)
  default = {
    "redpanda-managed" : "true",
  }
  description = <<-HELP
  Map of tag key/value pairs that will be included as conditional constraints on IAM resources. The redpanda-managed:true
  is a tag that the Redpanda logic applies to all resources it creates during both bootstrap (byoc apply) and provisioning.
  The agent may only modify IAM policies, and modify, delete or tag IAM roles, that carry all of these tags. If clusters
  share an AWS account, give every cluster the same tag key with a different value (for example
  redpanda-deployment = "<unique name>"), here and as a cloud provider tag on the cluster when you create it, so that no
  cluster can modify another's IAM. Tag sets that only differ are not enough: if every tag of one cluster is also on
  another, the first cluster's agent can still modify the second cluster's IAM. Set these tags when the
  cluster is created and do not add, remove or change them afterwards, here or on the cluster: the agent cannot re-tag
  the IAM resources it has already created, so it could no longer update or delete them, and deleting the cluster would
  hang.
  HELP
  validation {
    condition     = length(var.condition_tags) > 0
    error_message = "condition_tags must not be empty: the agent's IAM write permissions are scoped by these tags (see README)."
  }
}

variable "default_tags" {
  type        = map(string)
  default     = {}
  description = <<-HELP
  Map of keys and values that will be applied as tags to all resources
  HELP
}

# Unused, kept so callers that set it keep working.
# tflint-ignore: terraform_unused_declarations
variable "ignore_tags" {
  type        = list(string)
  default     = []
  description = <<-HELP
  List of tag keys that will be ignored during reconciliation of this terraform
  HELP
}

variable "enable_private_link" {
  type        = bool
  default     = false
  description = <<-HELP
  When true grants additional permissions required by Private Link. https://docs.redpanda.com/current/deploy/deployment-option/cloud/aws-privatelink/
  HELP
}

variable "common_prefix" {
  type        = string
  default     = "redpanda"
  description = <<-HELP
  Text to be included at the start of the name prefix on any objects supporting name prefixes.
  HELP
}

variable "create_rpk_user" {
  type        = bool
  default     = false
  description = <<-HELP
  The rpk user is one that can be used to test the minimum necessary permissions. It is not suggested for
  production use. When true this policy will be created, when false it will be skipped.
  HELP
}

variable "create_internet_gateway" {
  type        = bool
  default     = false
  description = <<-HELP
  When true, an Internet Gateway and route to the Gateway is created for inbound communication from Redpanda 
  Control Plane. This can be provisioned and managed separately. 
  HELP
}

variable "vpc_id" {
  type        = string
  default     = ""
  description = <<-HELP
  If the VPC is created and managed outside of this terraform the ID of the VPC should be provided and then VPC
  creation will be skipped.
  HELP
}

variable "vpc_cidr_block" {
  type        = string
  default     = "10.0.0.0/16"
  description = <<-HELP
  If the VPC is created and managed by this terraform this will be the cidr block of that VPC.
  HELP
}

variable "force_destroy_cloud_storage" {
  type        = bool
  default     = false
  description = <<-HELP
  When true the cloud storage bucket will be destroyed when running terraform destroy, even if it has contents.
  Normally recommended to keep this set to false, but may be set to true during certain types of testing.
  HELP
}

variable "force_destroy_management_bucket" {
  type        = bool
  default     = true
  description = <<-HELP
  When true the management bucket will be destroyed when running terraform destroy, even if it contains
  versioned Terraform state objects. Defaults to true to preserve existing module behavior. Set to false in
  production deployments where the operator wants terraform destroy to fail rather than silently delete state.
  HELP
}

variable "create_s3_gateway_endpoint" {
  type        = bool
  default     = true
  description = <<-HELP
  When true the module creates an S3 gateway VPC endpoint inside the VPC. Set to false when the BYOVPC already
  has an S3 gateway endpoint attached to its private route tables (managed by the customer's networking IaC) to
  avoid duplicating the endpoint.
  HELP
}

variable "public_subnet_map_public_ip_on_launch" {
  type        = bool
  default     = true
  description = <<-HELP
  Controls map_public_ip_on_launch on subnets created from var.public_subnet_cidrs. Defaults to true to preserve
  existing module behavior. Set to false in environments where SCPs deny ec2:ModifySubnetAttribute or where the
  operator does not want auto-assigned public IPs.
  HELP
}

variable "source_cluster_bucket_names" {
  type        = set(string)
  default     = []
  description = <<-HELP
  Set of bucket names associated with redpanda clusters for which this cluster may be a read replica. For more information see:
  https://docs.redpanda.com/redpanda-cloud/get-started/cluster-types/byoc/remote-read-replicas/
  HELP
}

variable "reader_cluster_id" {
  type        = string
  default     = ""
  description = <<-HELP
  ID of the redpanda cluster. Only required when source_cluster_bucket_arns is provided. For more information see:
  https://docs.redpanda.com/redpanda-cloud/get-started/cluster-types/byoc/remote-read-replicas/
  HELP
}

variable "network_exclude_zone_ids" {
  type        = list(string)
  default     = []
  description = <<-HELP
  A list of availability zone IDs to exclude from automatic AZ selection. Optional.
  Only used when network_multi_az is true.
  HELP
}

variable "enable_redpanda_connect" {
  type        = bool
  default     = true
  description = <<-HELP
  When true grants additional permissions required by Redpanda Connect.
  HELP
}

variable "enable_redpanda_sql" {
  type        = bool
  default     = false
  description = <<-HELP
  When true grants additional permissions and resources required by Redpanda SQL.
  HELP
}

variable "create_rpsql_public_access_block" {
  type        = bool
  default     = true
  description = <<-HELP
  When true (and enable_redpanda_sql is true), manages an aws_s3_bucket_public_access_block that blocks all public
  access to the Redpanda SQL cloud storage bucket. Set to false only when s3:PutBucketPublicAccessBlock is denied
  (for example by an SCP). Account-level Block Public Access is strongly recommended in that case; check it with
  `aws s3control get-public-access-block --account-id <id>`.

  On a new deployment, false leaves the bucket with the bucket-level Block Public Access settings that S3 enables
  on every new bucket by default, but Terraform does not manage or detect drift on them.

  On an existing deployment, first run
  `terraform state rm 'module.<name>.aws_s3_bucket_public_access_block.rpsql[0]'` (use the full module path),
  then set this to false. Without that step Terraform plans to DELETE the bucket-level public access block. The
  delete also needs s3:PutBucketPublicAccessBlock, so it fails under the same SCP, and where it succeeds it
  removes the protection.
  HELP
}

# tflint-ignore: terraform_unused_declarations
variable "create_private_s3_route" {
  type        = bool
  default     = false
  description = <<-HELP
  DEPRECATED: When private subnets are created externally, s3 routes will never be created here and are also expected
  to be created externally. This variable will be removed in a future release.
  HELP
}

variable "create_eks_nodegroup_service_linked_role" {
  type        = bool
  default     = true
  description = <<-HELP
  When true, ensures the EKS node group service-linked role exists in the AWS account. This role is required for
  EKS managed node groups and may not exist in brand new AWS accounts. Set to false if you manage this role
  separately or if the automatic creation is causing issues in your environment.
  HELP
}

variable "enable_glue_iceberg_catalog" {
  type        = bool
  default     = false
  description = <<-HELP
  When true, permits AWS Glue Data Catalog access for the Iceberg REST catalog
  integration (cluster configuration `iceberg_catalog_type=rest` pointed at the
  Glue endpoint with `aws_sigv4`/`sts`): adds the Glue actions to the agent
  permissions boundary and creates the `glue-iceberg` policy, both scoped to
  the Glue catalog/database/table ARNs in this account and region. The brokers
  and the Redpanda SQL engine call Glue via agent-created IRSA roles that
  exist only after cluster creation — see the "AWS Glue Iceberg catalog"
  section of the README for the post-cluster attachments of
  `glue_iceberg_policy_arn` (brokers) and `glue_iceberg_read_only_policy_arn`
  or, for Iceberg writes, `glue_iceberg_rpsql_policy_arn` (Redpanda SQL).
  HELP
}

variable "glue_iceberg_namespaces" {
  type        = list(string)
  default     = ["redpanda"]
  description = <<-HELP
  Glue databases that hold the cluster's Iceberg topic tables: the cluster
  configuration `iceberg_default_catalog_namespace` (default `redpanda`). Scopes
  the read-only Redpanda SQL policy (`glue_iceberg_read_only_policy_arn`).
  HELP
  validation {
    condition     = length(var.glue_iceberg_namespaces) > 0
    error_message = "glue_iceberg_namespaces must list at least one Glue database."
  }
}

variable "enable_public_private_connections" {
  type        = bool
  default     = false
  description = <<-HELP
  Allow this VPC to host a cluster that has both public and private connections. Adds an ingress rule for the
  public connection's Redpanda broker ports (30042-30044) from 0.0.0.0/0 on the Redpanda node security
  group. The private connection's ports (30092-30094) stay restricted to private ranges: the public connection
  is reached over the internet-facing seed load balancer and these node ports, while the private
  connection remains reachable only from inside the VPC.
  Requires public subnets in every AZ that hosts broker nodes (see public_subnet_ids).
  HELP
}

variable "egress_endpoint_subnet_cidrs" {
  type        = list(string)
  default     = []
  description = <<-HELP
  CIDRs of subnets to create for Redpanda Connect egress connection endpoints, one per availability
  zone, in the same zone order as private_subnet_cidrs. Only when this module creates the VPC; with
  vpc_id set, use egress_endpoint_subnet_ids. Requires enable_redpanda_connect. Setting this or
  egress_endpoint_subnet_ids also creates the endpoint security group. Mutually exclusive with
  egress_endpoint_subnet_ids.
  HELP
}

variable "egress_endpoint_subnet_ids" {
  type        = list(string)
  default     = []
  description = <<-HELP
  IDs of existing subnets in this VPC for Redpanda Connect egress connection endpoints, at most one
  per availability zone. They must also cover every zone the cluster uses; the module can't see the
  cluster's zones, so that is checked when the network is created. Requires enable_redpanda_connect.
  Setting this or egress_endpoint_subnet_cidrs also creates the endpoint security group. Mutually
  exclusive with egress_endpoint_subnet_cidrs.
  HELP
}
