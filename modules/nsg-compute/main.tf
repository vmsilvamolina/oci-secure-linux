##############################################################################
# Module: nsg-compute
# Description: Creates an OCI Network Security Group (NSG) with least-
#              privilege ingress/egress rules for compute instances.
#
#              NSGs are preferred over Security Lists because they apply
#              at the VNIC level, enabling microsegmentation within subnets.
#
# CIS OCI Benchmark controls:
#   6.2 - Ensure no security group allows unrestricted ingress from 0.0.0.0/0
#   6.3 - Ensure no security group allows unrestricted egress to 0.0.0.0/0
##############################################################################

terraform {
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5"
}

# ---------------------------------------------------------------------------
# Network Security Group
# ---------------------------------------------------------------------------
resource "oci_core_network_security_group" "this" {
  compartment_id = var.compartment_id
  vcn_id         = var.vcn_id
  display_name   = var.display_name
  defined_tags   = var.defined_tags

  freeform_tags = merge(var.tags, {
    "lz-managed"   = "true"
    "nsg-purpose"  = var.display_name
  })
}

# ---------------------------------------------------------------------------
# Ingress Rules
# ---------------------------------------------------------------------------

# SSH from OCI Bastion internal CIDR only (not 0.0.0.0/0)
resource "oci_core_network_security_group_security_rule" "ssh_bastion" {
  count = var.allow_bastion_ssh ? 1 : 0

  network_security_group_id = oci_core_network_security_group.this.id
  direction                 = "INGRESS"
  protocol                  = "6"  # TCP
  description               = "Allow SSH from OCI Bastion service CIDR only"

  source      = var.bastion_cidr
  source_type = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = 22
      max = 22
    }
  }
}

# Custom application ports — ingress
resource "oci_core_network_security_group_security_rule" "app_ingress" {
  for_each = {
    for rule in var.ingress_rules :
    "${rule.description}-${rule.port}" => rule
  }

  network_security_group_id = oci_core_network_security_group.this.id
  direction                 = "INGRESS"
  protocol                  = "6"  # TCP
  description               = each.value.description

  source      = each.value.source_cidr
  source_type = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = each.value.port
      max = each.value.port
    }
  }
}

# Allow ICMP type 3 (Destination Unreachable) — needed for MTU path discovery
resource "oci_core_network_security_group_security_rule" "icmp_type3" {
  network_security_group_id = oci_core_network_security_group.this.id
  direction                 = "INGRESS"
  protocol                  = "1"  # ICMP
  description               = "Allow ICMP type 3 (Destination Unreachable) for MTU path discovery"

  source      = "0.0.0.0/0"
  source_type = "CIDR_BLOCK"

  icmp_options {
    type = 3
  }
}

# ---------------------------------------------------------------------------
# Egress Rules
# ---------------------------------------------------------------------------

# Allow HTTPS egress to Oracle services (OS updates, OCI APIs)
resource "oci_core_network_security_group_security_rule" "egress_https_oracle" {
  network_security_group_id = oci_core_network_security_group.this.id
  direction                 = "EGRESS"
  protocol                  = "6"  # TCP
  description               = "Allow HTTPS egress for OCI service endpoints and OS Management updates"

  destination      = "0.0.0.0/0"
  destination_type = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = 443
      max = 443
    }
  }
}

# Allow egress to iSCSI boot volume (OCI requirement for instances)
resource "oci_core_network_security_group_security_rule" "egress_iscsi" {
  network_security_group_id = oci_core_network_security_group.this.id
  direction                 = "EGRESS"
  protocol                  = "6"  # TCP
  description               = "Allow iSCSI traffic to boot volume (OCI platform requirement)"

  destination      = "169.254.2.0/24"
  destination_type = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = 3260
      max = 3260
    }
  }
}

# Custom egress rules
resource "oci_core_network_security_group_security_rule" "custom_egress" {
  for_each = {
    for rule in var.egress_rules :
    "${rule.description}-${rule.port}" => rule
  }

  network_security_group_id = oci_core_network_security_group.this.id
  direction                 = "EGRESS"
  protocol                  = "6"  # TCP
  description               = each.value.description

  destination      = each.value.destination_cidr
  destination_type = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = each.value.port
      max = each.value.port
    }
  }
}
