// -----------------------------
// Redpanda Connect egress connection endpoints
// -----------------------------
// Redpanda Connect places a VPC endpoint per egress connection in these subnets, with this security
// group attached. Pass the egress_endpoint_* outputs to the network's customer-managed resources.

locals {
  egress_endpoints_enabled = var.enable_redpanda_connect && (
    length(var.egress_endpoint_subnet_cidrs) > 0 || length(var.egress_endpoint_subnet_ids) > 0
  )
  egress_endpoint_subnet_arns = (
    length(var.egress_endpoint_subnet_ids) > 0 ? data.aws_subnet.egress_endpoint[*].arn : aws_subnet.egress_endpoint[*].arn
  )
}

data "aws_subnet" "egress_endpoint" {
  count = length(var.egress_endpoint_subnet_ids)
  id    = var.egress_endpoint_subnet_ids[count.index]
}

resource "terraform_data" "egress_endpoint_subnets_not_both" {
  lifecycle {
    precondition {
      condition     = !(length(var.egress_endpoint_subnet_ids) > 0 && length(var.egress_endpoint_subnet_cidrs) > 0)
      error_message = "Set only one of egress_endpoint_subnet_ids (existing subnets) or egress_endpoint_subnet_cidrs (create them)."
    }
    precondition {
      condition     = local.create_vpc || length(var.egress_endpoint_subnet_cidrs) == 0
      error_message = "egress_endpoint_subnet_cidrs requires this module to create the VPC. With vpc_id set, supply existing subnets via egress_endpoint_subnet_ids instead."
    }
  }
}

resource "terraform_data" "egress_endpoints_require_redpanda_connect" {
  lifecycle {
    precondition {
      condition     = var.enable_redpanda_connect || (length(var.egress_endpoint_subnet_ids) == 0 && length(var.egress_endpoint_subnet_cidrs) == 0)
      error_message = "egress_endpoint_subnet_ids and egress_endpoint_subnet_cidrs require enable_redpanda_connect = true."
    }
  }
}

resource "terraform_data" "egress_endpoint_subnets_per_zone" {
  lifecycle {
    # element() wraps, so more CIDRs than zones would put two endpoint subnets in one zone.
    precondition {
      condition     = !local.create_vpc || length(var.egress_endpoint_subnet_cidrs) <= length(local.zones)
      error_message = "egress_endpoint_subnet_cidrs takes at most one CIDR per availability zone."
    }
    # Endpoint subnet i goes in element(local.zones, i), and local.zones starts with var.zones, the
    # cluster's zones. The module pads local.zones to three for its own subnets, so a single-AZ
    # cluster needs only one endpoint subnet.
    precondition {
      condition = !local.create_private_subnets || length(var.egress_endpoint_subnet_cidrs) == 0 || (
        length(var.egress_endpoint_subnet_cidrs) >= min(length(var.zones), length(var.private_subnet_cidrs))
      )
      error_message = "egress_endpoint_subnet_cidrs needs one CIDR for each availability zone in zones."
    }
  }
}

# Whether the subnets cover every zone the cluster uses is checked when the network is created,
# because the module does not know the cluster's zones.
resource "terraform_data" "egress_endpoint_subnet_ids_in_vpc" {
  lifecycle {
    precondition {
      condition     = alltrue([for s in data.aws_subnet.egress_endpoint : s.vpc_id == data.aws_vpc.redpanda.id])
      error_message = "egress_endpoint_subnet_ids must be subnets of this VPC."
    }
    precondition {
      condition     = length(distinct(data.aws_subnet.egress_endpoint[*].availability_zone_id)) == length(data.aws_subnet.egress_endpoint)
      error_message = "egress_endpoint_subnet_ids takes at most one subnet per availability zone."
    }
  }
}

# The endpoint subnets hold only endpoint interfaces; the cluster refuses shared ones at network create.
resource "terraform_data" "egress_endpoint_subnets_dedicated" {
  lifecycle {
    precondition {
      condition = length(setintersection(
        toset(var.egress_endpoint_subnet_ids), toset(concat(var.private_subnet_ids, var.public_subnet_ids)),
      )) == 0
      error_message = "egress_endpoint_subnet_ids must be dedicated subnets, not any of private_subnet_ids or public_subnet_ids."
    }
  }
}

# Redpanda Connect leaves tag keys with a colon off the endpoints it creates, so the boundary's
# aws:RequestTag check for such a condition tag would refuse every endpoint.
resource "terraform_data" "egress_endpoints_condition_tag_keys" {
  lifecycle {
    precondition {
      condition     = !local.egress_endpoints_enabled || alltrue([for key in keys(var.condition_tags) : length(regexall(":", key)) == 0])
      error_message = "condition_tags keys can't contain a colon when egress endpoints are enabled: Redpanda Connect can't tag its endpoints with them."
    }
  }
}

resource "aws_subnet" "egress_endpoint" {
  count                   = local.create_vpc && local.egress_endpoints_enabled ? length(var.egress_endpoint_subnet_cidrs) : 0
  vpc_id                  = data.aws_vpc.redpanda.id
  availability_zone_id    = element(local.zones, count.index)
  cidr_block              = var.egress_endpoint_subnet_cidrs[count.index]
  map_public_ip_on_launch = false
  tags                    = var.default_tags

  depends_on = [
    terraform_data.egress_endpoint_subnets_not_both,
    terraform_data.egress_endpoints_require_redpanda_connect,
    terraform_data.egress_endpoint_subnets_per_zone,
    terraform_data.egress_endpoint_subnet_ids_in_vpc,
    terraform_data.egress_endpoint_subnets_dedicated,
    terraform_data.egress_endpoints_condition_tag_keys,
  ]
}

resource "aws_security_group" "egress_endpoint" {
  count       = local.egress_endpoints_enabled ? 1 : 0
  name_prefix = "${var.common_prefix}-rpcn-egress-"
  description = "Redpanda Connect egress connection endpoints"
  vpc_id      = data.aws_vpc.redpanda.id
  tags        = var.default_tags
  lifecycle {
    create_before_destroy = true
  }
}

# Pipelines reach an endpoint on whatever port its service listens on.
resource "aws_security_group_rule" "redpanda_connect_to_egress_endpoints" {
  count                    = local.egress_endpoints_enabled ? 1 : 0
  security_group_id        = aws_security_group.egress_endpoint[0].id
  type                     = "ingress"
  protocol                 = "tcp"
  from_port                = 0
  to_port                  = 65535
  source_security_group_id = aws_security_group.redpanda_connect[0].id
  description              = "Redpanda Connect pipelines to egress connection endpoints"
}
