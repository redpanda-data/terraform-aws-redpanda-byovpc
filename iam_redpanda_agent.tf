locals {
  # Roles and policies the agent creates while provisioning a cluster are named
  # redpanda-<redpanda_id>-<name> (the id is a 20-character xid), plus a few legacy names. These
  # name patterns are only a coarse first filter: a name from another deployment or the customer
  # can still match. Ownership is enforced by the conditions on the write statements (this
  # deployment's permission boundary for roles, its condition_tags for policies and role tags) and
  # by the RedpandaAgentDeny* statements.
  redpanda_id_wildcard = join("", [for _ in range(20) : "?"])
  # The role connect-api runs as (aws-redpanda-applications in cloudv2).
  redpanda_connect_role_arn_pattern = "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-redpanda-connect"
  agent_writable_role_arns = [
    "arn:aws:iam::${local.aws_account_id}:role/redpanda-cloud-storage-manager-*",
    "arn:aws:iam::${local.aws_account_id}:role/redpanda-console-secrets-manager-*",
    "arn:aws:iam::${local.aws_account_id}:role/redpanda-connectors-secrets-manager-*",
    "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-redpanda-connect",
    "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-redpanda-connect-pipeline",
    "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-operator-role",
    "arn:aws:iam::${local.aws_account_id}:role/redpanda-${local.redpanda_id_wildcard}-*",
  ]
  agent_writable_policy_arns = [
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-cloud-storage-manager-*",
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-console-secrets-manager-*",
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-connectors-secrets-manager-*",
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-connect-secrets-manager",
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-connect-pipeline-secrets-manager",
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-secrets-reader-operator",
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-cluster-secrets-reader",
    "arn:aws:iam::${local.aws_account_id}:policy/redpanda-${local.redpanda_id_wildcard}-*",
  ]

  # Every IAM role and policy this module creates carries this tag, and
  # RedpandaAgentDenyModuleOwnedIAMWrites forbids every agent from modifying anything that does, so
  # one deployment's agent cannot rewrite another deployment's agent role or policies.
  module_owned_tag_key = "redpanda-byovpc-module-owned"
  module_iam_tags      = merge(var.default_tags, { (local.module_owned_tag_key) = "true" })

  agent_denied_iam_write_actions = [
    "iam:AttachRolePolicy",
    "iam:DeleteRole",
    "iam:DeleteRolePermissionsBoundary",
    "iam:DeleteRolePolicy",
    "iam:DetachRolePolicy",
    "iam:PutRolePermissionsBoundary",
    "iam:PutRolePolicy",
    "iam:TagRole",
    "iam:UntagRole",
    "iam:UpdateAssumeRolePolicy",
    "iam:UpdateRole",
    "iam:UpdateRoleDescription",
    "iam:CreatePolicyVersion",
    "iam:DeletePolicy",
    "iam:DeletePolicyVersion",
    "iam:SetDefaultPolicyVersion",
    "iam:TagPolicy",
    "iam:UntagPolicy",
  ]

  # Roles and policies this module creates for the customer. The agent reads and passes them, and
  # RedpandaAgentDenyCustomerOwnedIAMWrites forbids it from modifying them.
  module_role_arns = concat([
    aws_iam_role.redpanda_agent.arn,
    aws_iam_role.redpanda_node_group.arn,
    aws_iam_role.redpanda_utility_node_group.arn,
    aws_iam_role.connectors_node_group.arn,
    aws_iam_role.k8s_cluster.arn,
    ], var.enable_redpanda_connect ? [aws_iam_role.redpanda_connect_node_group[0].arn] : [],
  var.enable_redpanda_sql ? [aws_iam_role.rpsql_node_group[0].arn] : [])
  module_utility_policy_arns = [
    aws_iam_policy.aws_ebs_csi_driver_policy.arn,
    aws_iam_policy.cert_manager.arn,
    aws_iam_policy.external_dns_policy.arn,
    aws_iam_policy.load_balancer_controller_policy["1"].arn,
    aws_iam_policy.load_balancer_controller_policy["2"].arn,
    aws_iam_policy.cluster_autoscaler_policy.arn,
  ]
}

data "aws_iam_policy_document" "redpanda_agent1" {
  statement {
    effect = "Allow"
    actions = [
      # The following autoscaling actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazonec2autoscaling.html
      "autoscaling:DescribeScalingActivities",
      "autoscaling:DescribeAutoScalingGroups",
      "autoscaling:DescribeTags",
      "autoscaling:DescribeTerminationPolicyTypes",
      "autoscaling:DescribeInstanceRefreshes",
      "autoscaling:DescribeLaunchConfigurations",

      # The following cloudwatch actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazoncloudwatch.html
      "cloudwatch:GetMetricData",

      # The following ec2 actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazonec2.html
      "ec2:DescribeAccountAttributes",
      "ec2:DescribeImages",
      "ec2:DescribeInstances",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeLaunchTemplateVersions",
      "ec2:DescribeLaunchTemplates",
      "ec2:DescribePlacementGroups",
      "ec2:DescribeVpcs",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeSecurityGroupRules",
      "ec2:DescribeInternetGateways",
      "ec2:DescribeNatGateways",
      "ec2:DescribeRouteTables",
      "ec2:DescribeSubnets",
      "ec2:DescribeVpcPeeringConnections",
      "ec2:DescribeNetworkAcls",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeAvailabilityZones",
      "ec2:DescribeVpcEndpoints",
      "ec2:DescribeVpcEndpointServices",
      "ec2:DescribeVolumes",
      "ec2:DescribeTags",
      "ec2:DescribeInstanceStatus",
      # The following elasticloadbalancing actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_awselasticloadbalancingv2.html
      "elasticloadbalancing:DescribeLoadBalancers",
      "elasticloadbalancing:DescribeListeners",
      "elasticloadbalancing:DescribeTargetGroups",
      "elasticloadbalancing:DescribeTags",
      "elasticloadbalancing:DescribeLoadBalancerAttributes",
      "elasticloadbalancing:DescribeTargetGroupAttributes",
      "elasticloadbalancing:DescribeListenerAttributes",

      # The following iam actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_awsidentityandaccessmanagementiam.html
      "iam:ListPolicies",
      "iam:ListRoles",

      # The following route53 actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazonroute53.html
      "route53:CreateHostedZone",
    ]
    resources = ["*"]
  }
  statement {
    effect = "Allow"
    actions = [
      "route53:GetChange",
    ]
    resources = [
      # the ID of the change is not known prior to creating the change and does not support user specification of the id
      # or an id prefix
      "arn:aws:route53:::change/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "route53:GetHostedZone",
      "route53:GetDNSSEC",
      "route53:ListTagsForResource",
      "route53:ListResourceRecordSets",
      "route53:ChangeResourceRecordSets",
      "route53:ChangeTagsForResource",
      "route53:DeleteHostedZone",
    ]
    resources = [
      # the ID of the hosted zone is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:route53:::hostedzone/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:DescribeVpcAttribute",
    ]
    resources = [
      data.aws_vpc.redpanda.arn
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:CreateLaunchTemplate",
    ]
    resources = [
      # the ID of the launch template is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:launch-template/*"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:CreatePlacementGroup",
    ]
    resources = [
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:placement-group/redpanda-*-pg"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test = "StringEquals"

        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:CreateLaunchTemplateVersion"
    ]
    resources = [
      # the ID of the launch template is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:launch-template/*"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "ec2:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:DeletePlacementGroup",
    ]
    resources = [
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:placement-group/redpanda-*-pg"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:CreateTags",
    ]
    resources = [
      # the ID of the launch template is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:launch-template/*",

      # the ID of the instance is not known until after the cluster has been created (and even after that is subject to
      # change) and does not support user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:instance/*",

      # The ID of the volume is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:volume/*",

      "arn:aws:ec2:${var.region}::image/*",

      "arn:aws:ec2:${var.region}:${local.aws_account_id}:placement-group/redpanda-*-pg",

      # the ID of the VPC endpoint service is not known until after the cluster has been created and does not support
      # user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint-service/*",

      # The ID of the network interface is not known until after the cluster has been created and does not support
      # user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:network-interface/*",
    ]
    condition {
      test     = "StringEquals"
      variable = "ec2:CreateAction"
      values = [
        "CreateLaunchTemplate",
        "RunInstances",
        "CreateVpcEndpointServiceConfiguration",
        "CreatePlacementGroup"
      ]
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:CreateTags",
      "ec2:DeleteTags",
    ]
    resources = [
      # the ID of the launch template is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:launch-template/*",

      # the ID of the instance is not known until after the cluster has been created (and even after that is subject to
      # change) and does not support user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:instance/*",

      # The ID of the volume is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:volume/*",

      "arn:aws:ec2:${var.region}::image/*",

      "arn:aws:ec2:${var.region}:${local.aws_account_id}:placement-group/redpanda-*-pg",

      # the ID of the VPC endpoint service is not known until after the cluster has been created and does not support
      # user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint-service/*",

      # The ID of the network interface is not known until after the cluster has been created and does not support
      # user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:network-interface/*",
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:DeleteLaunchTemplate",
      "ec2:ModifyLaunchTemplate",
    ]
    resources = [
      # the ID of the launch template is not known until after the cluster has been created and does not support user
      # specification of the id or an id prefix
      "arn:aws:ec2:*:${local.aws_account_id}:launch-template/*",
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "ec2:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "eks:*",
    ]
    resources = [
      "arn:aws:eks:*:${local.aws_account_id}:cluster/redpanda-*",
      "arn:aws:eks:*:${local.aws_account_id}:nodegroup/redpanda-*",
      "arn:aws:eks:*:${local.aws_account_id}:addon/*",
      # access-entry resource is required to grant IAM principals access to the EKS cluster
      # with EKS Access Entries. UpdateAccessEntry/DeleteAccessEntry/DescribeAccessEntry/
      # AssociateAccessPolicy/DisassociateAccessPolicy are scoped to the access-entry
      # resource type, not the cluster ARN above.
      # https://docs.aws.amazon.com/eks/latest/userguide/access-entries.html
      "arn:aws:eks:*:${local.aws_account_id}:access-entry/redpanda-*",
    ]
  }

}

data "aws_iam_policy_document" "redpanda_agent2" {
  statement {
    effect = "Allow"
    actions = [
      "autoscaling:CreateOrUpdateTags",
      "autoscaling:DeleteTags",
    ]
    resources = [
      "arn:aws:autoscaling:*:${local.aws_account_id}:autoScalingGroup:*:autoScalingGroupName/redpanda*",
      "arn:aws:autoscaling:*:${local.aws_account_id}:autoScalingGroup:*:autoScalingGroupName/eks-redpanda*",
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "iam:GetOpenIDConnectProvider",
      "iam:DeleteOpenIDConnectProvider",
      "iam:CreateOpenIDConnectProvider",
      "iam:TagOpenIDConnectProvider",
      "iam:UntagOpenIDConnectProvider",
    ]
    resources = [
      "arn:aws:iam::${local.aws_account_id}:oidc-provider/oidc.eks.*.amazonaws.com",
      "arn:aws:iam::${local.aws_account_id}:oidc-provider/oidc.eks.*.amazonaws.com/id/*",
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListPolicyVersions",
      "iam:ListPolicyTags",
    ]
    resources = concat(local.module_utility_policy_arns, [
      # redpanda_agent1 and redpanda_agent2, cannot be referenced by object due to cycle
      "arn:aws:iam::${local.aws_account_id}:policy/${var.common_prefix}-agent-*-*",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-connectors-secrets-manager-*",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-connect-secrets-manager",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-connect-pipeline-secrets-manager",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-connect-egress",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-secrets-reader-operator",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-cluster-secrets-reader",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-console-secrets-manager-*",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-cloud-storage-manager-*",
      "arn:aws:iam::aws:policy/Amazon*",
      ], var.enable_redpanda_sql ? [
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-oxla-api",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-oxla-cluster",
      "arn:aws:iam::${local.aws_account_id}:policy/redpanda-*-redpanda-oxla-cluster-iceberg",
    ] : [])
  }

  statement {
    effect = "Allow"
    actions = [
      "iam:GetRole",
      "iam:PassRole",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:ListRolePolicies",
      "iam:ListRoleTags",
    ]
    resources = concat([
      "arn:aws:iam::${local.aws_account_id}:role/redpanda-cloud-storage-manager-*",
      "arn:aws:iam::${local.aws_account_id}:role/redpanda-console-secrets-manager-*",
      "arn:aws:iam::${local.aws_account_id}:role/redpanda-connectors-secrets-manager-*",
      "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-redpanda-connect",
      "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-redpanda-connect-pipeline",
      "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-operator-role",
      "arn:aws:iam::${local.aws_account_id}:role/aws-service-role/eks-nodegroup.amazonaws.com/AWSServiceRoleForAmazonEKSNodegroup",
      ], local.module_role_arns,
      var.enable_redpanda_sql ? [
        "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-redpanda-oxla-api",
        "arn:aws:iam::${local.aws_account_id}:role/redpanda-*-redpanda-oxla-cluster",
    ] : [])
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:*",
    ]
    resources = [
      aws_s3_bucket.management.arn,
      "${aws_s3_bucket.management.arn}/*",
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:List*",
      "s3:Get*",
    ]
    resources = [
      aws_s3_bucket.redpanda_cloud_storage.arn,
      "${aws_s3_bucket.redpanda_cloud_storage.arn}/*",
    ]
  }

  dynamic "statement" {
    for_each = var.enable_redpanda_sql ? [aws_s3_bucket.rpsql[0].arn] : []
    content {
      effect = "Allow"
      actions = [
        "s3:List*",
        "s3:Get*",
      ]
      resources = [
        statement.value,
        "${statement.value}/*",
      ]
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "dynamodb:DescribeTable",
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:DeleteItem",
    ]
    resources = [
      aws_dynamodb_table.terraform_locks.arn,
      "${aws_dynamodb_table.terraform_locks.arn}/*",
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "autoscaling:*",
    ]
    resources = [
      "arn:aws:autoscaling:*:${local.aws_account_id}:autoScalingGroup:*:autoScalingGroupName/redpanda*",
      "arn:aws:autoscaling:*:${local.aws_account_id}:autoScalingGroup:*:autoScalingGroupName/eks-redpanda*",
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "autoscaling:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:TerminateInstances",
      "ec2:RebootInstances",
    ]
    resources = [
      # the ID of the instance is not known until after the cluster has been created (and even after that is subject to
      # change) and does not support user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:instance/*"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "ec2:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }
  statement {
    sid    = "RedpandaAgentEKSOIDCProviderCACertThumbprintUpdate"
    effect = "Allow"
    actions = [
      "iam:UpdateOpenIDConnectProviderThumbprint",
    ]
    resources = [
      "arn:aws:iam::${local.aws_account_id}:oidc-provider/oidc.eks.*.amazonaws.com",
      "arn:aws:iam::${local.aws_account_id}:oidc-provider/oidc.eks.*.amazonaws.com/id/*",
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "iam:CreateServiceLinkedRole",
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["eks.amazonaws.com"]
    }
  }
}

# Statements whose resource lists scale with module input (subnet count, enabled features) live in
# their own policy so that growth cannot push the fixed-size chunks over the AWS managed policy
# size quota of 6144 non-whitespace characters. Keyed as "4" in aws_iam_policy.redpanda_agent;
# "3" is data.aws_iam_policy_document.agent_permissions_boundary_scoped_iam.
data "aws_iam_policy_document" "redpanda_agent4" {
  statement {
    effect = "Allow"
    actions = [
      "ec2:RunInstances",
    ]
    resources = concat(
      [
        # the ID of the instance is not known until after the cluster has been created (and even after that is subject to
        # change) and does not support user specification of the id or an id prefix
        "arn:aws:ec2:*:${local.aws_account_id}:instance/*",

        # The ID of the network interface is not known until after the cluster has been created and does not support
        # user specification of the id or an id prefix
        "arn:aws:ec2:*:${local.aws_account_id}:network-interface/*",

        # The ID of the volume is not known until after the cluster has been created and does not support user
        # specification of the id or an id prefix
        "arn:aws:ec2:*:${local.aws_account_id}:volume/*",

        "arn:aws:ec2:*:${local.aws_account_id}:security-group/*",

        # the ID of the launch template is not known until after the cluster has been created and does not support user
        # specification of the id or an id prefix
        "arn:aws:ec2:*:${local.aws_account_id}:launch-template/*",

        "arn:aws:ec2:*::image/*",
      ],
      # Both tiers, matching iam_rpk_user.tf. Broker pools are launched by the EC2 Auto Scaling
      # service under its own service-linked role, not this one, so dual works without the public
      # ARNs -- but granting only one tier here is arbitrary and fails confusingly if that changes.
      [for o in data.aws_subnet.private : o["arn"]],
    [for o in data.aws_subnet.public : o["arn"]])
  }

  statement {
    sid    = "RedpandaAgentInstanceProfile"
    effect = "Allow"
    actions = [
      "iam:GetInstanceProfile",
      "iam:TagInstanceProfile",
    ]
    resources = concat([
      aws_iam_instance_profile.redpanda_agent.arn,
      aws_iam_instance_profile.redpanda_node_group.arn,
      aws_iam_instance_profile.utility.arn,
      aws_iam_instance_profile.connectors_node_group.arn
      ], var.enable_redpanda_connect ? [aws_iam_instance_profile.redpanda_connect_node_group[0].arn] : [],
    var.enable_redpanda_sql ? [aws_iam_instance_profile.rpsql_node_group[0].arn] : [])
  }
}

# Keyed as "5" in aws_iam_policy.redpanda_agent. Kept out of chunk 4 so it doesn't eat the headroom
# chunk 4 keeps for subnet growth. The boot-diagnostics statements are here and not in chunk 1,
# which already has several statements that grow with each condition_tags entry.
data "aws_iam_policy_document" "redpanda_agent5" {
  # Boot diagnostics for nodes that never join the cluster. The console grant covers every instance
  # that carries all of condition_tags. With the default redpanda-managed = "true", that is every
  # Redpanda-managed instance in the region, other deployments' included (see condition_tags in the
  # README). GetConsoleScreenshot is read-only except for its WakeUp option, which sends input to
  # wake the instance from sleep or standby; IAM has no condition key to block it.
  statement {
    sid    = "RedpandaAgentNodeConsole"
    effect = "Allow"
    actions = [
      "ec2:GetConsoleOutput",
      "ec2:GetConsoleScreenshot",
    ]
    resources = [
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:instance/*"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "ec2:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    sid    = "RedpandaAgentEKSControlPlaneLogs"
    effect = "Allow"
    actions = [
      "logs:DescribeLogStreams",
      "logs:GetLogEvents",
      "logs:FilterLogEvents",
    ]
    resources = [
      # The cluster ID, and so the EKS cluster name, is not known when the module is applied, so this
      # covers every Redpanda EKS cluster in the region (redpanda-<20-character id>). IAM authorizes
      # FilterLogEvents on the whole log group, so the agent can read every control-plane log type
      # the cluster sends there, the audit log included, not only the authenticator log.
      "arn:aws:logs:${var.region}:${local.aws_account_id}:log-group:/aws/eks/redpanda-${local.redpanda_id_wildcard}/cluster:*"
    ]
  }

  statement {
    # The agent's own role and policies, the permission boundary, and every role and policy this
    # module creates for the customer are customer-owned: the agent may read and pass them but never
    # modify them. The Allow statements are scoped so they don't match these today; an explicit Deny
    # wins over any Allow, so a broader pattern added later still cannot let the agent rewrite its
    # own permissions, its trust policy or the boundary, or escalate through a customer role.
    sid     = "RedpandaAgentDenyCustomerOwnedIAMWrites"
    effect  = "Deny"
    actions = local.agent_denied_iam_write_actions
    resources = concat(local.module_role_arns, local.module_utility_policy_arns, [
      aws_iam_policy.agent_permission_boundary.arn,
      # agent policy chunks (this one included) and the rpk user policies, which reference them;
      # cannot be referenced by object due to cycle
      "arn:aws:iam::${local.aws_account_id}:policy/${var.common_prefix}-agent-*-*",
      "arn:aws:iam::${local.aws_account_id}:policy/${var.common_prefix}-rpk-user-*",
      # The role Redpanda's bootstrap tooling (cloudv2 tools/byo_resources) creates for the rpk user
      # policies. This module does not create it; an rpk role under any other name is not covered.
      "arn:aws:iam::${local.aws_account_id}:role/${var.common_prefix}-rpk-user-role-*",
      ], var.enable_private_link ? [aws_iam_policy.redpanda_agent_private_link[0].arn] : [],
      var.enable_glue_iceberg_catalog ? [aws_iam_policy.glue_iceberg[0].arn] : [],
    var.enable_glue_iceberg_catalog && var.enable_redpanda_sql ? [aws_iam_policy.glue_iceberg_read_only[0].arn, aws_iam_policy.glue_iceberg_rpsql[0].arn] : [])
  }

  statement {
    # The statement above covers this deployment's module objects by ARN. This one covers every
    # deployment's (on this module version or later), whatever its common_prefix, by the tag each
    # carries, so no agent can rewrite another deployment's agent role or policies.
    sid       = "RedpandaAgentDenyModuleOwnedIAMWrites"
    effect    = "Deny"
    actions   = local.agent_denied_iam_write_actions
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/${local.module_owned_tag_key}"
      values   = ["true"]
    }
  }
}

# The agent will need to create 5 roles that can only be created after the kubernetes cluster has been created:
# console secretes manager
# connectors secrets manager
# cloud storage manager
# redpanda connect
# redpanda connect pipeline
#
# The reason these roles must be created after the kubernetes cluster is that they configure an assume role policy
# which depends on the oidc provider for the cluster. This is unique to the cluster and cannot be created or known
# in advance.
#
# To alleviate the risk of allowing the agent to create roles we define a permission boundary such that any roles
# created by the agent cannot grant permissions beyond the cope of the permission boundary.
# ref: https://aws.amazon.com/blogs/security/when-and-where-to-use-iam-permissions-boundaries/
# The agent can create roles, but those roles are have these maximum boundaries
data "aws_iam_policy_document" "agent_permission_boundary" {

  # Redpanda Connect egress connections: the Redpanda Connect role creates and manages VPC endpoints
  # in this VPC, so that pipelines reach services through AWS PrivateLink. Every statement is for that
  # role only, since this boundary caps every role the agent creates. Only with endpoint subnets.
  dynamic "statement" {
    for_each = local.egress_endpoints_enabled ? [1] : []
    content {
      sid    = "ConnectEgressDescribe"
      effect = "Allow"
      actions = [
        "ec2:DescribeNetworkInterfaces",
        "ec2:DescribeSubnets",
        "ec2:DescribeVpcEndpointServices",
        "ec2:DescribeVpcEndpoints",
      ]
      resources = ["*"]
      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = [local.redpanda_connect_role_arn_pattern]
      }
    }
  }

  # A new endpoint carries the condition tags, so ConnectEgressOwnEndpoints keeps tag, modify and
  # delete to endpoints of this deployment.
  dynamic "statement" {
    for_each = local.egress_endpoints_enabled ? [1] : []
    content {
      sid       = "ConnectEgressCreateEndpoints"
      effect    = "Allow"
      actions   = ["ec2:CreateVpcEndpoint"]
      resources = ["arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint/*"]
      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = [local.redpanda_connect_role_arn_pattern]
      }
      dynamic "condition" {
        for_each = var.condition_tags
        content {
          test     = "StringEquals"
          variable = "aws:RequestTag/${condition.key}"
          values   = [condition.value]
        }
      }
    }
  }

  # The endpoint subnets and their security group by ARN. CreateVpcEndpoint sends no ec2:Vpc for a
  # subnet, and connect-api calls ModifyVpcEndpoint with AddSubnetIds when a service gains a zone, so
  # neither may be conditioned on ec2:Vpc.
  dynamic "statement" {
    for_each = local.egress_endpoints_enabled ? [1] : []
    content {
      sid     = "ConnectEgressThisVPCSubnetsAndGroups"
      effect  = "Allow"
      actions = ["ec2:CreateVpcEndpoint", "ec2:ModifyVpcEndpoint"]
      resources = concat(
        local.egress_endpoint_subnet_arns,
        [aws_security_group.egress_endpoint[0].arn],
      )
      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = [local.redpanda_connect_role_arn_pattern]
      }
    }
  }

  # This VPC, and any endpoint service in the region, AWS-owned services included. Redpanda Connect
  # creates every endpoint with private DNS off; this boundary does not check that.
  dynamic "statement" {
    for_each = local.egress_endpoints_enabled ? [1] : []
    content {
      sid     = "ConnectEgressThisVPCAnyService"
      effect  = "Allow"
      actions = ["ec2:CreateVpcEndpoint"]
      resources = [
        data.aws_vpc.redpanda.arn,
        "arn:aws:ec2:${var.region}:*:vpc-endpoint-service/*",
      ]
      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = [local.redpanda_connect_role_arn_pattern]
      }
    }
  }

  dynamic "statement" {
    for_each = local.egress_endpoints_enabled ? [1] : []
    content {
      sid       = "ConnectEgressTagOnCreate"
      effect    = "Allow"
      actions   = ["ec2:CreateTags"]
      resources = ["arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint/*"]
      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = [local.redpanda_connect_role_arn_pattern]
      }
      condition {
        test     = "StringEquals"
        variable = "ec2:CreateAction"
        values   = ["CreateVpcEndpoint"]
      }
    }
  }

  dynamic "statement" {
    for_each = local.egress_endpoints_enabled ? [1] : []
    content {
      sid    = "ConnectEgressOwnEndpoints"
      effect = "Allow"
      actions = [
        "ec2:CreateTags",
        "ec2:DeleteVpcEndpoints",
        "ec2:ModifyVpcEndpoint",
      ]
      resources = ["arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint/*"]
      condition {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = [local.redpanda_connect_role_arn_pattern]
      }
      dynamic "condition" {
        for_each = var.condition_tags
        content {
          test     = "StringEquals"
          variable = "aws:ResourceTag/${condition.key}"
          values   = [condition.value]
        }
      }
    }
  }

  # AWS Glue Data Catalog access for the Iceberg REST catalog integration.
  # The agent-created broker and Redpanda SQL IRSA roles are capped by this
  # boundary; without this statement no attached policy can grant Glue.
  dynamic "statement" {
    for_each = var.enable_glue_iceberg_catalog ? [1] : []
    content {
      sid    = "RedpandaIcebergGlue"
      effect = "Allow"
      actions = [
        "glue:GetCatalog",
        "glue:GetDatabase",
        "glue:GetDatabases",
        "glue:CreateDatabase",
        "glue:UpdateDatabase",
        "glue:DeleteDatabase",
        "glue:GetTable",
        "glue:GetTables",
        "glue:CreateTable",
        "glue:UpdateTable",
        "glue:DeleteTable",
      ]
      resources = [
        "arn:aws:glue:${var.region}:${local.aws_account_id}:catalog",
        "arn:aws:glue:${var.region}:${local.aws_account_id}:database/*",
        "arn:aws:glue:${var.region}:${local.aws_account_id}:table/*/*",
        # glue:DeleteDatabase is also authorized against the database's user-defined functions.
        "arn:aws:glue:${var.region}:${local.aws_account_id}:userDefinedFunction/*/*",
      ]
    }
  }
  statement {
    effect = "Allow"
    actions = [
      "secretsmanager:DescribeSecret",
      "secretsmanager:GetSecretValue"
    ]
    resources = [
      "arn:aws:secretsmanager:${var.region}:*:secret:redpanda/*/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:*",
    ]
    resources = [
      aws_s3_bucket.redpanda_cloud_storage.arn,
      "${aws_s3_bucket.redpanda_cloud_storage.arn}/*",
    ]
  }

  dynamic "statement" {
    for_each = var.enable_redpanda_sql ? [aws_s3_bucket.rpsql[0].arn] : []
    content {
      effect = "Allow"
      actions = [
        "s3:*",
      ]
      resources = [
        statement.value,
        "${statement.value}/*",
      ]
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "secretsmanager:CreateSecret",
      "secretsmanager:DeleteSecret",
      "secretsmanager:PutSecretValue",
      "secretsmanager:RestoreSecret",
      "secretsmanager:RotateSecret",
      "secretsmanager:TagResource",
      "secretsmanager:UntagResource",
      "secretsmanager:UpdateSecret"
    ]
    resources = [
      "arn:aws:secretsmanager:${var.region}:*:secret:redpanda/*/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      # The following secretsmanager actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_awssecretsmanager.html
      "secretsmanager:ListSecrets"
    ]
    resources = ["*"]
  }

  # The AWS Private Link controller (psc-controller, an agent-created IRSA role capped by this
  # boundary) manages the per-broker listeners and target groups on the cluster's NLB. Without this
  # statement every call it makes is denied ("no permissions boundary allows the
  # elasticloadbalancing:CreateListener action") and Private Link clusters cannot scale or upgrade
  # once the controller owns those resources. Same actions as its role policy in cloudv2
  # (terraform/provisioners/kubernetes-redpanda-aws/private_link_controller.tf).
  dynamic "statement" {
    for_each = var.enable_private_link ? [1] : []
    content {
      sid    = "RedpandaPrivateLinkControllerDescribe"
      effect = "Allow"
      actions = [
        # These elasticloadbalancing actions do not support resource types
        # https://docs.aws.amazon.com/service-authorization/latest/reference/list_awselasticloadbalancingv2.html
        "elasticloadbalancing:DescribeListeners",
        "elasticloadbalancing:DescribeTags",
        "elasticloadbalancing:DescribeTargetGroupAttributes",
        "elasticloadbalancing:DescribeTargetGroups",
        "elasticloadbalancing:DescribeTargetHealth",
      ]
      resources = ["*"]
    }
  }

  dynamic "statement" {
    for_each = var.enable_private_link ? [1] : []
    content {
      sid    = "RedpandaPrivateLinkControllerWrite"
      effect = "Allow"
      actions = [
        "elasticloadbalancing:AddTags",
        "elasticloadbalancing:RemoveTags",
        "elasticloadbalancing:CreateListener",
        "elasticloadbalancing:ModifyListener",
        "elasticloadbalancing:DeleteListener",
        "elasticloadbalancing:CreateTargetGroup",
        "elasticloadbalancing:DeleteTargetGroup",
        "elasticloadbalancing:ModifyTargetGroupAttributes",
      ]
      resources = [
        "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:loadbalancer/net/*",
        "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:listener/net/*",
        "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*",
      ]
    }
  }

  dynamic "statement" {
    for_each = data.aws_s3_bucket.source_bucket
    content {
      effect = "Allow"
      actions = [
        "s3:Get*",
        "s3:List*"
      ]
      resources = [
        "${statement.value.arn}/*",
        statement.value.arn
      ]
    }
  }
}

resource "aws_iam_policy" "agent_permission_boundary" {
  name_prefix = "${var.common_prefix}-agent-boundary-"
  policy      = data.aws_iam_policy_document.agent_permission_boundary.json
  tags        = local.module_iam_tags
}

data "aws_iam_policy_document" "agent_permissions_boundary_scoped_iam" {
  statement {
    # The agent may create policy documents as long as they have the required tags
    effect = "Allow"
    actions = [
      "iam:CreatePolicy",
    ]
    resources = ["*"]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    # The agent may modify only the policies it created for this deployment: every policy it creates
    # carries all of var.condition_tags (required above). IAM also authorizes iam:TagPolicy for the
    # tags passed to CreatePolicy, evaluating aws:ResourceTag against them, so this condition does
    # not block creation; it does stop the agent tagging its way into a policy it did not create.
    effect = "Allow"
    actions = [
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:TagPolicy",
      "iam:UntagPolicy",
      "iam:DeletePolicy",
      "iam:SetDefaultPolicyVersion",
    ]
    resources = local.agent_writable_policy_arns
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    # The agent will be permitted to create roles, but only if they contain the permission boundary
    effect = "Allow"
    actions = [
      "iam:CreateRole"
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values = [
        aws_iam_policy.agent_permission_boundary.arn
      ]
    }
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    # Roles the agent created for this deployment may be modified or deleted. Every such role carries
    # this deployment's permission boundary (required by CreateRole above), which no other deployment's
    # roles, no agent role and no customer role has.
    # The Service Authorization Reference does not list iam:PermissionsBoundary for DeleteRole,
    # UpdateAssumeRolePolicy, UpdateRole or UpdateRoleDescription, but IAM evaluates it for them, and
    # nothing else allows these actions. If that changes, DeleteRole is denied and cluster deletes hang.
    # The condition_tags check (every agent-created role has them, required by CreateRole above) is a
    # documented second check on which roles these actions reach; it does not remove that risk.
    effect = "Allow"
    actions = [
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:DeleteRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRole",
      "iam:UpdateRoleDescription",
    ]
    resources = local.agent_writable_role_arns
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values = [
        aws_iam_policy.agent_permission_boundary.arn
      ]
    }
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    # TagRole and UntagRole do not support iam:PermissionsBoundary, so they are scoped by the
    # deployment's condition tags instead. As with policies, IAM authorizes iam:TagRole for the tags
    # passed to CreateRole and evaluates aws:ResourceTag against them, so creation is unaffected.
    effect = "Allow"
    actions = [
      "iam:TagRole",
      "iam:UntagRole",
    ]
    resources = local.agent_writable_role_arns
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    # The permission boundary may not be removed from any role
    effect = "Deny"
    actions = [
      "iam:DeleteRolePermissionsBoundary"
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values = [
        aws_iam_policy.agent_permission_boundary.arn
      ]
    }
  }
}

data "aws_iam_policy_document" "redpanda_agent_private_link" {
  count = var.enable_private_link ? 1 : 0
  statement {
    effect = "Allow"
    actions = [
      "elasticloadbalancing:CreateListener",
    ]
    resources = [
      # the ID of the load balancer is not known until after the cluster has been created
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:loadbalancer/net/*"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  # ELB tagging permissions for CREATE operations
  # This statement allows tagging during resource creation
  # Uses aws:RequestTag condition to validate that the tags being applied during creation match condition_tags
  statement {
    effect = "Allow"
    actions = [
      "elasticloadbalancing:AddTags",
    ]
    resources = concat([
      # the ID of the load balancer is not known until after the cluster has been created
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:loadbalancer/net/*",

      # the ID of the listener is not known until after the cluster has been created
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:listener/net/*",

      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-rp-*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-kf-*/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-seed/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-console/*",
      ], var.enable_redpanda_sql ? [
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-oxla*",
    ] : [])
    # Limit this statement to create operations only
    condition {
      test     = "StringEquals"
      variable = "elasticloadbalancing:CreateAction"
      values = [
        "CreateListener",
        "CreateTargetGroup",
      ]
    }
    # Validate that the tags being applied during creation match our condition_tags
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  # ELB tagging permissions for UPDATE operations on existing resources
  # This statement allows tagging of existing ELB resources that already have the required tags
  # Uses aws:ResourceTag condition to validate that existing resources have the required condition_tags
  # This is necessary because aws:RequestTag only works during creation, not when modifying existing resources
  statement {
    effect = "Allow"
    actions = [
      "elasticloadbalancing:AddTags",
      "elasticloadbalancing:RemoveTags",
    ]
    resources = concat([
      # the ID of the load balancer is not known until after the cluster has been created
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:loadbalancer/net/*",

      # the ID of the listener is not known until after the cluster has been created
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:listener/net/*",

      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-rp-*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-kf-*/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-seed/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-console/*",
      ], var.enable_redpanda_sql ? [
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-oxla*",
    ] : [])
    # Validate that the existing resource already has the required condition_tags
    # This allows tagging operations on resources that were previously created with the correct tags
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "elasticloadbalancing:CreateTargetGroup",
    ]
    resources = concat([
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-rp-*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-kf-*/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-seed/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-console/*",
      ], var.enable_redpanda_sql ? [
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-oxla*",
    ] : [])
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "elasticloadbalancing:DeleteListener",
    ]
    resources = [
      # the ID of the listener is not known until after the cluster has been created
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:listener/net/*"
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "elasticloadbalancing:DeleteTargetGroup",
      "elasticloadbalancing:ModifyTargetGroupAttributes",
      "elasticloadbalancing:RegisterTargets",
    ]
    resources = concat([
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-rp-*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-kf-*/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-seed/*",
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-console/*",
      ], var.enable_redpanda_sql ? [
      "arn:aws:elasticloadbalancing:${var.region}:${local.aws_account_id}:targetgroup/*-oxla*",
    ] : [])
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:CreateVpcEndpointServiceConfiguration",
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:RequestTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
    resources = [
      # the ID of the VPC endpoint service is not known until after the cluster has been created and does not support
      # user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint-service/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "ec2:DeleteVpcEndpointServiceConfigurations",
      "ec2:ModifyVpcEndpointServiceConfiguration",
      "ec2:ModifyVpcEndpointServicePermissions",
      "ec2:AcceptVpcEndpointConnections",
      "ec2:CreateVpcEndpointConnectionNotification",
      "ec2:DeleteVpcEndpointConnectionNotifications",
      "ec2:ModifyVpcEndpointConnectionNotification",
      "ec2:ModifyVpcEndpointServicePayerResponsibility",
      "ec2:RejectVpcEndpointConnections",
      "ec2:StartVpcEndpointServicePrivateDnsVerification",
      "ec2:DescribeVpcEndpointServicePermissions",
    ]
    dynamic "condition" {
      for_each = var.condition_tags
      content {
        test     = "StringEquals"
        variable = "aws:ResourceTag/${condition.key}"
        values = [
          condition.value,
        ]
      }
    }
    resources = [
      # the ID of the VPC endpoint service is not known until after the cluster has been created and does not support
      # user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint-service/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "vpce:AllowMultiRegion",
    ]
    resources = [
      # the ID of the VPC endpoint service is not known until after the cluster has been created and does not support
      # user specification of the id or an id prefix
      "arn:aws:ec2:${var.region}:${local.aws_account_id}:vpc-endpoint-service/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      # The following ec2 actions do not support resource types
      # https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazonec2.html
      "ec2:DescribeVpcEndpointServiceConfigurations",
      "ec2:DescribeVpcEndpointConnectionNotifications",
      "ec2:DescribeVpcEndpointConnections",
    ]
    resources = ["*"]
  }
}

data "aws_iam_policy_document" "redpanda_agent_trust_ec2" {
  statement {
    effect = "Allow"
    actions = [
      "sts:AssumeRole"
    ]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "redpanda_agent" {
  name_prefix        = "${var.common_prefix}-agent-"
  path               = "/"
  assume_role_policy = data.aws_iam_policy_document.redpanda_agent_trust_ec2.json
  tags               = local.module_iam_tags
}

resource "aws_iam_instance_profile" "redpanda_agent" {
  name_prefix = "${var.common_prefix}-agent-"
  role        = aws_iam_role.redpanda_agent.name
  tags        = var.default_tags
}

resource "aws_iam_policy" "redpanda_agent" {
  for_each = {
    "1" = data.aws_iam_policy_document.redpanda_agent1
    "2" = data.aws_iam_policy_document.redpanda_agent2
    "3" = data.aws_iam_policy_document.agent_permissions_boundary_scoped_iam
    "4" = data.aws_iam_policy_document.redpanda_agent4
    "5" = data.aws_iam_policy_document.redpanda_agent5
  }
  name_prefix = "${var.common_prefix}-agent-${each.key}-"
  policy      = each.value.json
  tags        = local.module_iam_tags

  lifecycle {
    precondition {
      # AWS caps customer managed policy documents at 6144 characters excluding whitespace.
      # Failing here names the overfull chunk instead of returning a LimitExceeded 409 from
      # CreatePolicy. On an existing deployment it fails at plan time; on a new one the documents
      # reference resources created in the same apply, so it fails during the apply, before CreatePolicy.
      condition     = length(replace(each.value.json, "/\\s/", "")) <= 6144
      error_message = "Rendered agent policy chunk ${each.key} exceeds the AWS managed policy size quota of 6144 non-whitespace characters. Move statements to a chunk with headroom (or a new chunk)."
    }
  }
}

resource "aws_iam_role_policy_attachment" "redpanda_agent" {
  for_each = {
    "1" = aws_iam_policy.redpanda_agent["1"].arn,
    "2" = aws_iam_policy.redpanda_agent["2"].arn,
    "3" = aws_iam_policy.redpanda_agent["3"].arn,
    "4" = aws_iam_policy.redpanda_agent["4"].arn,
    "5" = aws_iam_policy.redpanda_agent["5"].arn
  }
  role       = aws_iam_role.redpanda_agent.name
  policy_arn = each.value
}

resource "aws_iam_policy" "redpanda_agent_private_link" {
  count       = var.enable_private_link ? 1 : 0
  name_prefix = "${var.common_prefix}-agent-pl-"
  policy      = data.aws_iam_policy_document.redpanda_agent_private_link[0].json
  tags        = local.module_iam_tags
}

resource "aws_iam_role_policy_attachment" "redpanda_agent_private_link" {
  count      = var.enable_private_link ? 1 : 0
  role       = aws_iam_role.redpanda_agent.name
  policy_arn = aws_iam_policy.redpanda_agent_private_link[0].arn
}
