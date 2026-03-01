##############################################################################
# Module: bastion
# Description: Provisions an OCI Bastion Service for secure, time-limited
#              SSH access to private compute instances — no public IP needed.
#
# OCI Bastion Service advantages over a self-managed bastion host:
#   - No VM to patch or maintain
#   - IAM-controlled sessions (auditable, time-limited)
#   - Sessions expire automatically (max 3 hours)
#   - No public IP on target instances
#
# Note: Sessions > 3 hours require a compute-based bastion (out of scope).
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
# OCI Bastion Service
# ---------------------------------------------------------------------------
resource "oci_bastion_bastion" "this" {
  bastion_type     = "STANDARD"
  compartment_id   = var.compartment_id
  target_subnet_id = var.target_subnet_id
  name             = var.name

  # Restrict which IPs can initiate Bastion sessions (your office/VPN CIDRs)
  client_cidr_block_allow_list = var.client_cidr_allow_list

  # Maximum session duration in seconds (max: 10800 = 3 hours)
  max_session_ttl_in_seconds = var.max_session_ttl_seconds

  freeform_tags = merge(var.tags, {
    "lz-managed" = "true"
    "bastion-env" = var.environment
  })
}

# ---------------------------------------------------------------------------
# Optional: Pre-create a Managed SSH session for each target instance
# Useful for automated access in pipelines or during provisioning
# ---------------------------------------------------------------------------
resource "oci_bastion_session" "managed_ssh" {
  for_each = var.create_sessions ? var.target_instances : {}

  bastion_id = oci_bastion_bastion.this.id

  display_name = "lz-session-${each.key}"

  key_details {
    public_key_content = each.value.ssh_public_key
  }

  target_resource_details {
    session_type                               = "MANAGED_SSH"
    target_resource_id                         = each.value.instance_id
    target_resource_operating_system_user_name = each.value.os_user
    target_resource_port                       = 22
    target_resource_private_ip_address         = each.value.private_ip
  }

  session_ttl_in_seconds = var.max_session_ttl_seconds

  key_type = "PUB"
}
