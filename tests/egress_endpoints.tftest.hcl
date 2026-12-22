# Redpanda Connect egress connection endpoints: the subnets, the security group, and the agent
# permission boundary statements that let the Redpanda Connect role manage endpoints in them. Uses a
# mocked AWS provider, so it makes no AWS calls. Run with `terraform test`.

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

  # Existing subnets are in the VPC passed as vpc_id unless a run says otherwise.
  mock_data "aws_subnet" {
    defaults = {
      cidr_block = "10.0.0.0/24"
      vpc_id     = "vpc-0123456789abcdef0"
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
    condition     = aws_security_group_rule.redpanda_connect_to_egress_endpoints[0].source_security_group_id == aws_security_group.redpanda_connect[0].id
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

  override_data {
    target = data.aws_subnet.egress_endpoint[0]
    values = { arn = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0bbbbbbbbbbbbbbb1", vpc_id = "vpc-0123456789abcdef0", availability_zone_id = "use2-az1" }
  }
  override_data {
    target = data.aws_subnet.egress_endpoint[1]
    values = { arn = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0bbbbbbbbbbbbbbb2", vpc_id = "vpc-0123456789abcdef0", availability_zone_id = "use2-az2" }
  }
  override_data {
    target = data.aws_subnet.egress_endpoint[2]
    values = { arn = "arn:aws:ec2:us-east-2:123456789012:subnet/subnet-0bbbbbbbbbbbbbbb3", vpc_id = "vpc-0123456789abcdef0", availability_zone_id = "use2-az3" }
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

# The module creates the VPC here, so the existing subnets are not in it either.
run "egress_endpoints_ids_and_cidrs_refused" {
  command = plan

  variables {
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26", "10.0.20.64/26", "10.0.20.128/26"]
    egress_endpoint_subnet_ids   = ["subnet-0bbbbbbbbbbbbbbb1"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets_not_both, terraform_data.egress_endpoint_subnet_ids_in_vpc]
}

run "egress_endpoints_without_redpanda_connect_refused" {
  command = plan

  variables {
    enable_redpanda_connect      = false
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26", "10.0.20.64/26", "10.0.20.128/26"]
  }

  expect_failures = [terraform_data.egress_endpoints_require_redpanda_connect]
}

run "egress_endpoints_cidrs_without_module_vpc_refused" {
  command = plan

  variables {
    vpc_id                       = "vpc-0123456789abcdef0"
    private_subnet_ids           = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26", "10.0.20.64/26", "10.0.20.128/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets_not_both]
}

run "egress_endpoints_more_cidrs_than_zones_refused" {
  command = plan

  variables {
    zones                        = ["use2-az1", "use2-az2", "use2-az3"]
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26", "10.0.20.64/26", "10.0.20.128/26", "10.0.20.192/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets_per_zone]
}

# Three zones and one endpoint subnet would leave two of the cluster's zones without one.
run "egress_endpoints_fewer_cidrs_than_zones_refused" {
  command = plan

  variables {
    zones                        = ["use2-az1", "use2-az2", "use2-az3"]
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets_per_zone]
}

# Redpanda Connect leaves tag keys with a colon off the endpoints it creates, so a condition tag
# with one would fail the boundary's aws:RequestTag check on every CreateVpcEndpoint.
run "egress_endpoints_colon_condition_tag_refused" {
  command = plan

  variables {
    condition_tags               = { "redpanda-managed" = "true", "team:owner" = "data" }
    egress_endpoint_subnet_cidrs = ["10.0.20.0/26", "10.0.20.64/26", "10.0.20.128/26"]
  }

  expect_failures = [terraform_data.egress_endpoints_condition_tag_keys]
}

run "egress_endpoints_private_subnet_refused" {
  command = plan

  variables {
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    egress_endpoint_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0bbbbbbbbbbbbbbb2"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets_dedicated]
}

run "egress_endpoints_public_subnet_refused" {
  command = plan

  variables {
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    public_subnet_ids          = ["subnet-0ccccccccccccccc1"]
    egress_endpoint_subnet_ids = ["subnet-0ccccccccccccccc1"]
  }

  expect_failures = [terraform_data.egress_endpoint_subnets_dedicated]
}

run "egress_endpoints_subnet_in_other_vpc_refused" {
  command = plan

  variables {
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    egress_endpoint_subnet_ids = ["subnet-0bbbbbbbbbbbbbbb1"]
  }

  override_data {
    target = data.aws_subnet.egress_endpoint[0]
    values = { vpc_id = "vpc-0fedcba9876543210", availability_zone_id = "use2-az1" }
  }

  expect_failures = [terraform_data.egress_endpoint_subnet_ids_in_vpc]
}

run "egress_endpoints_two_subnets_in_one_zone_refused" {
  command = plan

  variables {
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa3"]
    egress_endpoint_subnet_ids = ["subnet-0bbbbbbbbbbbbbbb1", "subnet-0bbbbbbbbbbbbbbb2"]
  }

  override_data {
    target = data.aws_subnet.egress_endpoint[0]
    values = { vpc_id = "vpc-0123456789abcdef0", availability_zone_id = "use2-az1" }
  }
  override_data {
    target = data.aws_subnet.egress_endpoint[1]
    values = { vpc_id = "vpc-0123456789abcdef0", availability_zone_id = "use2-az1" }
  }

  expect_failures = [terraform_data.egress_endpoint_subnet_ids_in_vpc]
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
