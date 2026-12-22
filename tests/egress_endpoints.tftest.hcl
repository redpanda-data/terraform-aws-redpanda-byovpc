# Redpanda Connect egress connection endpoints: the subnets, the security group, and the agent
# permission boundary statements that let the Redpanda Connect role manage endpoints in them. Uses the
# same mocks as tests/iam_guard.tftest.hcl, so it makes no AWS calls. Run with `terraform test`.

mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::000000000000:role/NOT-OVERRIDDEN"
    }
  }

  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::000000000000:policy/NOT-OVERRIDDEN"
    }
  }

  mock_resource "aws_iam_instance_profile" {
    defaults = {
      arn = "arn:aws:iam::000000000000:instance-profile/NOT-OVERRIDDEN"
    }
  }

  # Policy arguments are validated as JSON even under the mock.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  # Security group rules validate CIDRs taken from these.
  mock_data "aws_vpc" {
    defaults = {
      cidr_block = "10.0.0.0/16"
      arn        = "arn:aws:ec2:us-east-2:123456789012:vpc/vpc-0123456789abcdef0"
    }
  }

  mock_data "aws_subnet" {
    defaults = {
      cidr_block = "10.0.0.0/24"
    }
  }
}

variables {
  region         = "us-east-2"
  aws_account_id = "123456789012"
  # The mock does not stop provisioners, and this one runs `aws iam create-service-linked-role`.
  create_eks_nodegroup_service_linked_role = false
}

override_data {
  target = data.aws_caller_identity.current
  values = {
    account_id = "123456789012"
  }
}

override_data {
  target = data.aws_availability_zones.available_additional_zones
  values = {
    zone_ids = ["use2-az1", "use2-az2", "use2-az3"]
    names    = ["us-east-2a", "us-east-2b", "us-east-2c"]
  }
}


# The agent's policy documents get distinct placeholder JSON so iam_guard.py can tell which document
# each attached policy came from. A new document attached to the agent needs an entry here.

override_data {
  target = data.aws_iam_policy_document.redpanda_agent1
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Id\":\"redpanda_agent1\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.redpanda_agent2
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Id\":\"redpanda_agent2\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.agent_permissions_boundary_scoped_iam
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Id\":\"agent_permissions_boundary_scoped_iam\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.redpanda_agent4
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Id\":\"redpanda_agent4\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.redpanda_agent5
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Id\":\"redpanda_agent5\",\"Statement\":[]}"
  }
}

override_data {
  target = data.aws_iam_policy_document.redpanda_agent_private_link
  values = {
    json = "{\"Version\":\"2012-10-17\",\"Id\":\"redpanda_agent_private_link\",\"Statement\":[]}"
  }
}

# IAM roles

override_resource {
  target = aws_iam_role.redpanda_agent
  values = {
    name = "redpanda-agent-20261102000000000000000001"
    arn  = "arn:aws:iam::123456789012:role/redpanda-agent-20261102000000000000000001"
  }
}

override_resource {
  target = aws_iam_role.redpanda_node_group
  values = {
    name = "redpanda-rp-20261102000000000000000002"
    arn  = "arn:aws:iam::123456789012:role/redpanda-rp-20261102000000000000000002"
  }
}

override_resource {
  target = aws_iam_role.redpanda_utility_node_group
  values = {
    name = "redpanda-util-20261102000000000000000003"
    arn  = "arn:aws:iam::123456789012:role/redpanda-util-20261102000000000000000003"
  }
}

override_resource {
  target = aws_iam_role.connectors_node_group
  values = {
    name = "redpanda-connect-20261102000000000000000004"
    arn  = "arn:aws:iam::123456789012:role/redpanda-connect-20261102000000000000000004"
  }
}

override_resource {
  target = aws_iam_role.k8s_cluster
  values = {
    name = "redpanda-cluster-20261102000000000000000005"
    arn  = "arn:aws:iam::123456789012:role/redpanda-cluster-20261102000000000000000005"
  }
}

override_resource {
  target = aws_iam_role.redpanda_connect_node_group
  values = {
    name = "redpanda-rpcn-20261102000000000000000006"
    arn  = "arn:aws:iam::123456789012:role/redpanda-rpcn-20261102000000000000000006"
  }
}

override_resource {
  target = aws_iam_role.rpsql_node_group
  values = {
    name = "redpanda-rpsql-20261102000000000000000007"
    arn  = "arn:aws:iam::123456789012:role/redpanda-rpsql-20261102000000000000000007"
  }
}

# Instance profiles

override_resource {
  target = aws_iam_instance_profile.redpanda_agent
  values = {
    arn = "arn:aws:iam::123456789012:instance-profile/redpanda-agent-20261102000000000000000011"
  }
}

override_resource {
  target = aws_iam_instance_profile.redpanda_node_group
  values = {
    arn = "arn:aws:iam::123456789012:instance-profile/redpanda-rp-20261102000000000000000012"
  }
}

override_resource {
  target = aws_iam_instance_profile.utility
  values = {
    arn = "arn:aws:iam::123456789012:instance-profile/redpanda-util-20261102000000000000000013"
  }
}

override_resource {
  target = aws_iam_instance_profile.connectors_node_group
  values = {
    arn = "arn:aws:iam::123456789012:instance-profile/redpanda-connect-20261102000000000000000014"
  }
}

override_resource {
  target = aws_iam_instance_profile.redpanda_connect_node_group
  values = {
    arn = "arn:aws:iam::123456789012:instance-profile/redpanda-rpcn-20261102000000000000000015"
  }
}

override_resource {
  target = aws_iam_instance_profile.rpsql_node_group
  values = {
    arn = "arn:aws:iam::123456789012:instance-profile/redpanda-rpsql-20261102000000000000000016"
  }
}

# Managed policies

override_resource {
  target = aws_iam_policy.redpanda_agent["1"]
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-agent-1-20261102000000000000000021"
  }
}

override_resource {
  target = aws_iam_policy.redpanda_agent["2"]
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-agent-2-20261102000000000000000022"
  }
}

override_resource {
  target = aws_iam_policy.redpanda_agent["3"]
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-agent-3-20261102000000000000000023"
  }
}

override_resource {
  target = aws_iam_policy.redpanda_agent["4"]
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-agent-4-20261102000000000000000024"
  }
}

override_resource {
  target = aws_iam_policy.redpanda_agent["5"]
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-agent-5-20261102000000000000000025"
  }
}

override_resource {
  target = aws_iam_policy.redpanda_agent_private_link
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-agent-pl-20261102000000000000000026"
  }
}

override_resource {
  target = aws_iam_policy.agent_permission_boundary
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-agent-boundary-20261102000000000000000027"
  }
}

override_resource {
  target = aws_iam_policy.aws_ebs_csi_driver_policy
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-aws_ebs_csi_driver-20261102000000000000000031"
  }
}

override_resource {
  target = aws_iam_policy.cert_manager
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-cert_manager_policy-20261102000000000000000032"
  }
}

override_resource {
  target = aws_iam_policy.external_dns_policy
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-external_dns_policy-20261102000000000000000033"
  }
}

override_resource {
  target = aws_iam_policy.load_balancer_controller_policy["1"]
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-load_balancer_controller_1-20261102000000000000000034"
  }
}

override_resource {
  target = aws_iam_policy.load_balancer_controller_policy["2"]
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-load_balancer_controller_2-20261102000000000000000035"
  }
}

override_resource {
  target = aws_iam_policy.cluster_autoscaler_policy
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-rp-autoscaler-20261102000000000000000036"
  }
}

override_resource {
  target = aws_iam_policy.glue_iceberg
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-glue-iceberg-20261102000000000000000037"
  }
}

override_resource {
  target = aws_iam_policy.glue_iceberg_read_only
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-glue-iceberg-ro-20261102000000000000000038"
  }
}

override_resource {
  target = aws_iam_policy.glue_iceberg_rpsql
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-glue-iceberg-rpsql-20261102000000000000000041"
  }
}

override_resource {
  target = aws_iam_policy.byovpc_rpk_user_1
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-rpk-user-1_20261102000000000000000039"
  }
}

override_resource {
  target = aws_iam_policy.byovpc_rpk_user_2
  values = {
    arn = "arn:aws:iam::123456789012:policy/redpanda-rpk-user-2_20261102000000000000000040"
  }
}

# Storage

override_resource {
  target = aws_s3_bucket.management
  values = {
    arn = "arn:aws:s3:::rp-123456789012-us-east-2-mgmt-20261102000000000000000050"
  }
}

override_resource {
  target = aws_s3_bucket.redpanda_cloud_storage
  values = {
    arn = "arn:aws:s3:::redpanda-cloud-storage-20261102000000000000000051"
  }
}

override_resource {
  target = aws_s3_bucket.rpsql
  values = {
    arn = "arn:aws:s3:::redpanda-rpsql-cloud-storage-20261102000000000000000052"
  }
}

# The six private subnets of private_subnet_cidrs. Each needs its own ARN: the provider drops
# duplicate resources from a policy document.

override_data {
  target = data.aws_subnet.private[0]
  values = {
    cidr_block = "10.0.0.0/24"
    arn        = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0123456789abcdef0"
  }
}

override_data {
  target = data.aws_subnet.private[1]
  values = {
    cidr_block = "10.0.2.0/24"
    arn        = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0123456789abcdef1"
  }
}

override_data {
  target = data.aws_subnet.private[2]
  values = {
    cidr_block = "10.0.4.0/24"
    arn        = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0123456789abcdef2"
  }
}

override_data {
  target = data.aws_subnet.private[3]
  values = {
    cidr_block = "10.0.6.0/24"
    arn        = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0123456789abcdef3"
  }
}

override_data {
  target = data.aws_subnet.private[4]
  values = {
    cidr_block = "10.0.8.0/24"
    arn        = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0123456789abcdef4"
  }
}

override_data {
  target = data.aws_subnet.private[5]
  values = {
    cidr_block = "10.0.10.0/24"
    arn        = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0123456789abcdef5"
  }
}

override_resource {
  target = aws_dynamodb_table.terraform_locks
  values = {
    arn = "arn:aws:dynamodb:us-east-2:123456789012:table/rp-123456789012-us-east-2-mgmt-tflock-abcdefghij"
  }
}

# Redpanda Connect egress connection endpoints, in subnets this module creates.
run "egress_endpoints_created_subnets" {
  command = apply

  variables {
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26", "10.0.20.64/26", "10.0.20.128/26"]
  }

  assert {
    condition     = length(output.egress_endpoint_subnet_arns) == 3 && output.egress_endpoint_security_group_arn != null
    error_message = "the endpoint subnets and security group should be output"
  }
  assert {
    condition     = aws_security_group_rule.egress_endpoint_from_redpanda_connect[0].source_security_group_id == aws_security_group.redpanda_connect[0].id
    error_message = "the endpoint security group should admit the Redpanda Connect nodes"
  }
  assert {
    condition = toset([
      for s in data.aws_iam_policy_document.agent_permission_boundary.statement : s.sid
      if startswith(s.sid == null ? "" : s.sid, "ConnectEgress")
      ]) == toset([
      "ConnectEgressDescribe",
      "ConnectEgressCreateEndpoints",
      "ConnectEgressThisVPCSubnetsAndGroups",
      "ConnectEgressThisVPCAnyService",
      "ConnectEgressTagOnCreate",
      "ConnectEgressOwnEndpoints",
    ])
    error_message = "the boundary should render exactly the six ConnectEgress statements"
  }
  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.agent_permission_boundary.statement :
      s.condition != null && [
        for c in s.condition : "${c.test} ${join(",", c.values)}" if c.variable == "aws:PrincipalArn"
      ] == ["ArnLike arn:aws:iam::123456789012:role/redpanda-*-redpanda-connect"]
      if startswith(s.sid == null ? "" : s.sid, "ConnectEgress")
    ])
    error_message = "every ConnectEgress statement should be for the Redpanda Connect role only"
  }
  assert {
    condition = contains(one([
      for s in data.aws_iam_policy_document.agent_permission_boundary.statement : s.resources
      if s.sid == "ConnectEgressThisVPCSubnetsAndGroups"
    ]), aws_security_group.egress_endpoint[0].arn)
    error_message = "the endpoint security group should be among the subnets-and-groups resources"
  }
  assert {
    condition     = aws_security_group.egress_endpoint[0].tags == var.default_tags
    error_message = "the endpoint security group should carry default_tags"
  }
  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.agent_permission_boundary.statement : [
        for c in(s.condition == null ? [] : s.condition) : c.variable != "ec2:Vpc" && c.variable != "ec2:VpceServiceOwner"
      ] if startswith(s.sid == null ? "" : s.sid, "ConnectEgress")
    ]))
    error_message = "no ConnectEgress statement may be conditioned on ec2:Vpc or ec2:VpceServiceOwner"
  }
}

# Redpanda Connect egress connection endpoints, in existing subnets of an existing VPC.
run "egress_endpoints_existing_subnets" {
  command = apply

  variables {
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    egress_endpoint_subnet_ids = ["subnet-0bbbbbbbbbbbbbbb1", "subnet-0bbbbbbbbbbbbbbb2", "subnet-0bbbbbbbbbbbbbbb3"]
  }

  assert {
    condition = jsonencode(output.egress_endpoint_subnet_arns) == jsonencode([
      "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0bbbbbbbbbbbbbbb1",
      "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0bbbbbbbbbbbbbbb2",
      "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0bbbbbbbbbbbbbbb3",
    ])
    error_message = "the existing endpoint subnets should be output as ARNs"
  }
  assert {
    condition = contains(flatten([
      for s in data.aws_iam_policy_document.agent_permission_boundary.statement : s.resources
      if s.sid == "ConnectEgressThisVPCSubnetsAndGroups"
    ]), "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0bbbbbbbbbbbbbbb1")
    error_message = "the boundary should pin the endpoint subnets by ARN"
  }
}

run "egress_endpoints_off_without_subnets" {
  command = apply

  assert {
    condition     = length(output.egress_endpoint_subnet_arns) == 0 && output.egress_endpoint_security_group_arn == null
    error_message = "without endpoint subnets nothing should be created"
  }
  assert {
    condition = length([
      for s in data.aws_iam_policy_document.agent_permission_boundary.statement : s
      if startswith(s.sid == null ? "" : s.sid, "ConnectEgress")
    ]) == 0
    error_message = "without endpoint subnets the boundary should allow no endpoint actions"
  }
}

run "egress_endpoints_ids_and_cidrs_refused" {
  command = plan

  variables {
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26"]
    egress_endpoint_subnet_ids   = ["subnet-0bbbbbbbbbbbbbbb1"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

run "egress_endpoints_need_redpanda_connect" {
  command = plan

  variables {
    enable_redpanda_connect      = false
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

run "egress_endpoints_cidrs_need_module_vpc" {
  command = plan

  variables {
    vpc_id                       = "vpc-0123456789abcdef0"
    private_subnet_ids           = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

run "egress_endpoints_one_cidr_per_zone" {
  command = plan

  variables {
    zones                        = ["use2-az1", "use2-az2", "use2-az3"]
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26", "10.0.20.64/26", "10.0.20.128/26", "10.0.20.192/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

# The private subnets span three zones, so one endpoint subnet would leave two zones without one.
run "egress_endpoints_one_cidr_per_private_zone" {
  command = plan

  variables {
    zones                        = ["use2-az1", "use2-az2", "use2-az3"]
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

# Redpanda Connect leaves tag keys with a colon off the endpoints it creates, so a condition tag
# with one would fail the boundary's aws:RequestTag check on every CreateVpcEndpoint.
run "egress_endpoints_colon_condition_tag_refused" {
  command = plan

  variables {
    condition_tags               = { "redpanda-managed" = "true", "team:owner" = "data" }
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

run "egress_endpoints_private_subnet_refused" {
  command = plan

  variables {
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    egress_endpoint_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0bbbbbbbbbbbbbbb2"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

run "egress_endpoints_public_subnet_refused" {
  command = plan

  variables {
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    public_subnet_ids          = ["subnet-0ccccccccccccccc1"]
    egress_endpoint_subnet_ids = ["subnet-0ccccccccccccccc1"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets]
}

# A single-AZ cluster passes its one zone; the module still spreads private subnets over three.
run "egress_endpoints_single_az" {
  command = plan

  variables {
    zones                        = ["use2-az1"]
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26"]
  }

  assert {
    condition     = length(aws_subnet.egress_endpoint) == 1
    error_message = "a single-AZ cluster should get one endpoint subnet"
  }
}
